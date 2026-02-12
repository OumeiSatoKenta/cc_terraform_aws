# 機能設計書 (Functional Design Document)

## システム構成図

```mermaid
graph TB
    subgraph Slack["Slack"]
        SlackUser[Slackユーザー]
        SlackApp[Slack App]
    end

    subgraph AWS["AWS Cloud (Serverless)"]
        subgraph APILayer["APIレイヤー"]
            WAF[AWS WAF v2]
            APIGW[API Gateway HTTP API]
        end

        subgraph ComputeLayer["コンピュートレイヤー"]
            LambdaSlack[Lambda: Slack Handler]
            SQS[SQS Queue]
            SQS_DLQ[SQS DLQ]
            LambdaProcessor[Lambda: Message Processor]
            LambdaNotionSync[Lambda: Notion Sync]
        end

        subgraph AILayer["AIレイヤー"]
            Agent[Bedrock Agent<br/>Claude 4.5 Sonnet]
            KB[Bedrock Knowledge Base]
            Embedding[Titan Embed Text v2]
        end

        subgraph StorageLayer["ストレージレイヤー"]
            S3Docs[S3: Documents]
            S3Vectors[S3 Vectors: Vector Bucket]
            S3VectorsIndex[S3 Vectors: Index]
        end

        subgraph SecurityLayer["セキュリティレイヤー"]
            KMS[AWS KMS]
            SecretsManager[Secrets Manager]
            IAM[IAM Roles & Policies]
            CloudTrail[CloudTrail]
        end

        subgraph ExternalSync["外部データ同期"]
            EventBridge[EventBridge Scheduler]
        end
    end

    subgraph External["外部サービス"]
        NotionAPI[Notion API]
    end

    SlackUser -->|メンション| SlackApp
    SlackApp -->|Events API| WAF
    WAF --> APIGW
    APIGW --> LambdaSlack
    LambdaSlack -->|ack 200| APIGW
    LambdaSlack -->|非同期| SQS
    SQS --> LambdaProcessor
    SQS_DLQ -.->|失敗メッセージ| SQS
    LambdaProcessor -->|InvokeAgent| Agent
    Agent -->|RAG検索| KB
    KB -->|Embedding| Embedding
    KB -->|ベクトル検索| S3Vectors
    S3Vectors --> S3VectorsIndex
    KB -->|ドキュメント取得| S3Docs
    LambdaProcessor -->|回答返信| SlackApp
    EventBridge -->|定期実行| LambdaNotionSync
    LambdaNotionSync -->|API経由取得| NotionAPI
    LambdaNotionSync -->|同期| S3Docs

    KMS -.->|暗号化| S3Docs
    KMS -.->|暗号化| S3Vectors
    KMS -.->|暗号化| SecretsManager
    SecretsManager -.->|トークン| LambdaSlack
    SecretsManager -.->|トークン| LambdaNotionSync
```

## 技術スタック

| 分類 | 技術 | 選定理由 |
|------|------|----------|
| IaC | Terraform (AWS Provider) | AWSリソースの宣言的管理、バージョン管理が可能 |
| Foundation Model | Anthropic Claude 4.5 Sonnet | 高品質な日本語応答、RAGとの親和性 |
| Embedding Model | Amazon Titan Embed Text v2 | Bedrockネイティブ、多言語対応、低コスト |
| ベクトルDB | Amazon S3 Vectors | サーバーレス、マネージド、Bedrock KB直接連携 |
| コンピュート | AWS Lambda (Python 3.12) | サーバーレス、イベント駆動、Slack Bolt対応 |
| API | API Gateway HTTP API | サーバーレス、低レイテンシ、Lambda統合 |
| キュー | Amazon SQS | サーバーレス、信頼性、DLQ対応 |
| 外部連携 | Slack Bolt for Python | 公式SDK、Lambda対応、署名検証組み込み |

## データモデル定義

### エンティティ: Slack質問メッセージ

```python
@dataclass
class SlackMessage:
    team_id: str           # Slackワークスペース ID
    channel_id: str        # チャンネル ID
    thread_ts: str         # スレッドタイムスタンプ
    user_id: str           # 質問者ユーザー ID
    text: str              # 質問テキスト（メンション除去済み）
    event_ts: str          # イベントタイムスタンプ
```

### エンティティ: Bedrock Agentセッション

```python
@dataclass
class AgentSession:
    session_id: str        # thread_ts から生成（スレッド単位）
    agent_id: str          # Bedrock Agent ID
    agent_alias_id: str    # Agent Alias ID
```

### エンティティ: 回答レスポンス

```python
@dataclass
class AgentResponse:
    answer: str            # 回答テキスト
    sources: list[Source]  # 出典情報リスト
    source_type: str       # "knowledge_base"

@dataclass
class Source:
    title: str             # ドキュメントタイトル
    uri: str               # S3 URI or Web URL
    excerpt: str           # 該当箇所の抜粋
```

## Bedrock Agent Instruction設計

Bedrock AgentのInstruction（指示文）は、エージェントの応答品質に直結する重要な設定項目である。
日本語Instructionを採用する理由: ユーザーがSlackから日本語で質問し、日本語で回答を受け取るユースケースのため、Instructionも日本語で統一して応答の一貫性を確保する。

Instructionは外部ファイル（`instruction.txt`）に分離し、`file()` 関数で読み込む。これにより：
- HCLとInstructionの関心を分離し、保守性を向上
- UTF-8テキストファイルとして明示的に管理（エンコーディングの安全性）
- Instruction単体でのレビュー・バージョン管理が容易

```
modules/bedrock-agent/
├── main.tf
├── variables.tf
├── outputs.tf
└── instruction.txt    # Agent Instruction（日本語テキスト）
```

```hcl
# modules/bedrock-agent/main.tf
resource "aws_bedrockagent_agent" "main" {
  agent_name                  = var.agent_name
  agent_resource_role_arn     = var.agent_role_arn
  foundation_model            = var.foundation_model_id
  customer_encryption_key_arn = var.kms_key_arn
  idle_session_ttl_in_seconds = 1800

  instruction = file("${path.module}/instruction.txt")
}
```

```text
# modules/bedrock-agent/instruction.txt
あなたは社内ナレッジRAGアシスタントです。
ユーザーの質問に対して、以下の手順で回答してください:

1. 質問の意図を理解する
2. ナレッジベースを検索して関連情報を取得する
3. 検索結果に基づいて、正確で分かりやすい回答を生成する
4. 回答には必ず出典（ソースドキュメント名やURL）を含める
5. 関連情報が見つからない場合は、その旨を正直に伝える

回答は日本語で、簡潔かつ丁寧に行ってください。
推測や想像で回答せず、ナレッジベースの情報のみに基づいて回答してください。
```
```

## コンポーネント設計

### Terraformリソース定義（Lambda共通パターン）

各Lambda関数は以下のパターンでTerraformリソースとして定義される。`source_code_hash` により、スクリプト編集時にTerraformが差分を検知し `terraform plan` で変更が表示される。

```hcl
# Lambda関数の共通定義パターン
resource "aws_lambda_function" "slack_handler" {
  function_name = "${var.project_name}-slack-handler"
  handler       = "index.handler"
  runtime       = "python3.12"
  timeout       = 10
  memory_size   = 256

  filename         = data.archive_file.slack_handler.output_path
  source_code_hash = data.archive_file.slack_handler.output_base64sha256

  role = var.lambda_execution_role_arn

  environment {
    variables = {
      QUEUE_URL              = var.sqs_queue_url
      SLACK_SECRET_ARN       = var.slack_secret_arn
      IDEMPOTENCY_TABLE_NAME = var.idempotency_table_name
    }
  }
}

resource "aws_lambda_function" "message_processor" {
  function_name = "${var.project_name}-message-processor"
  handler       = "index.handler"
  runtime       = "python3.12"
  timeout       = 120
  memory_size   = 512

  filename         = data.archive_file.message_processor.output_path
  source_code_hash = data.archive_file.message_processor.output_base64sha256

  role = var.processor_execution_role_arn

  environment {
    variables = {
      BEDROCK_AGENT_ID       = var.agent_id
      BEDROCK_AGENT_ALIAS_ID = var.agent_alias_id
      SLACK_SECRET_ARN       = var.slack_secret_arn
    }
  }
}

resource "aws_lambda_function" "notion_sync" {
  function_name = "${var.project_name}-notion-sync"
  handler       = "index.handler"
  runtime       = "python3.12"
  timeout       = 900
  memory_size   = 512

  filename         = data.archive_file.notion_sync.output_path
  source_code_hash = data.archive_file.notion_sync.output_base64sha256

  role = var.notion_sync_execution_role_arn

  environment {
    variables = {
      DOCS_BUCKET       = var.docs_bucket_name
      KB_ID             = var.knowledge_base_id
      DATA_SOURCE_ID     = var.datasource_id
      NOTION_SECRET_ARN = var.notion_secret_arn
    }
  }
}

# ソースコードのアーカイブ（スクリプト変更時に自動検知）
# 注: 以下はルートモジュールから参照する場合の例（path.module を使用）。
#      path.module はこのTerraformファイルが存在するディレクトリを指す。
#      ルートモジュールでは path.module == path.root だが、子モジュールでは異なる。
#      output_path は source_dir と別ディレクトリに出力し、ZIP自己包含を防止する。
#      pip install済みのpackage/ディレクトリを参照する（ビルド手順は開発ガイドライン参照）。
data "archive_file" "slack_handler" {
  type        = "zip"
  source_dir  = "${path.module}/lambda/slack_handler/package"
  output_path = "${path.module}/build/slack_handler.zip"
}

data "archive_file" "message_processor" {
  type        = "zip"
  source_dir  = "${path.module}/lambda/message_processor/package"
  output_path = "${path.module}/build/message_processor.zip"
}

data "archive_file" "notion_sync" {
  type        = "zip"
  source_dir  = "${path.module}/lambda/notion_sync/package"
  output_path = "${path.module}/build/notion_sync.zip"
}
```

**差分検知の仕組み**: `data "archive_file"` がソースディレクトリをZIP化し、`source_code_hash` にSHA256ハッシュを設定する。Lambdaソースコードを編集すると、次回の `terraform plan` でハッシュの差分が検出され、Lambda関数の更新がプランに含まれる。

**SQS Event Source Mappingの部分バッチ失敗設定**:
```hcl
# Message Processor LambdaのSQS Event Source Mapping
resource "aws_lambda_event_source_mapping" "sqs_to_processor" {
  event_source_arn                   = var.sqs_queue_arn
  function_name                      = aws_lambda_function.message_processor.arn
  batch_size                         = 10
  maximum_batching_window_in_seconds = 5

  function_response_types = ["ReportBatchItemFailures"]
}
```

> **注**: `function_response_types = ["ReportBatchItemFailures"]` を設定することで、Lambda関数が返す `batchItemFailures` 配列に含まれるメッセージのみが再試行される。これにより、バッチ内の成功レコードが重複処理されることを防止する。

### 1. Slack Handler Lambda

**責務**:
- Slack Events APIからのHTTPリクエストを受信
- Slack署名の検証（セキュリティ）
- URL Verification Challenge への応答
- メッセージをSQSキューに送信して即座にack (200) を返す

**処理フロー**:
```python
import json
import logging
import os
import re

import boto3
from aws_lambda_powertools.utilities.idempotency import (
    DynamoDBPersistenceLayer,
    IdempotencyConfig,
    idempotent,
)
from slack_sdk.signature import SignatureVerifier

logger = logging.getLogger()
logger.setLevel(logging.INFO)

sqs = boto3.client("sqs")
secrets_client = boto3.client("secretsmanager")
QUEUE_URL = os.environ["QUEUE_URL"]
SLACK_SECRET_ARN = os.environ["SLACK_SECRET_ARN"]

# Idempotency設定（Slackリトライによる重複処理を防止）
persistence_layer = DynamoDBPersistenceLayer(
    table_name=os.environ["IDEMPOTENCY_TABLE_NAME"]
)
idempotency_config = IdempotencyConfig(
    event_key_jmespath="body",  # HTTP bodyをキーとして使用（event_tsを含む）
    expires_after_seconds=300,  # 5分間の冪等性保証（Slackリトライ間隔を十分カバー）
)


def get_slack_signing_secret() -> str:
    """Secrets ManagerからSlack Signing Secretを取得する。"""
    response = secrets_client.get_secret_value(SecretId=SLACK_SECRET_ARN)
    return json.loads(response["SecretString"])["signing_secret"]


def verify_slack_signature(event: dict) -> None:
    """Slack署名を検証する。検証失敗時はValueErrorを送出。"""
    verifier = SignatureVerifier(get_slack_signing_secret())
    # ヘッダーキーを小文字に正規化（API Gatewayのプロキシ統合ではケースが異なる場合がある）
    headers = {k.lower(): v for k, v in event.get("headers", {}).items()}
    body = event.get("body", "")
    timestamp = headers.get("x-slack-request-timestamp", "")
    signature = headers.get("x-slack-signature", "")
    if not verifier.is_valid(body, timestamp, signature):
        raise ValueError("Invalid Slack signature")


@idempotent(config=idempotency_config, persistence_store=persistence_layer)
def handler(event, context):
    try:
        # 1. Slack署名検証
        verify_slack_signature(event)

        body = json.loads(event.get("body", "{}"))

        # 2. URL Verification (初回設定時)
        if body.get("type") == "url_verification":
            return {
                "statusCode": 200,
                "body": json.dumps({"challenge": body.get("challenge")}),
            }

        # 3. app_mentionイベントの処理
        slack_event = body.get("event", {})
        if slack_event.get("type") == "app_mention":
            sqs.send_message(QueueUrl=QUEUE_URL, MessageBody=json.dumps(body))
            return {"statusCode": 200}

        return {"statusCode": 200}
    except ValueError as e:
        logger.warning(f"Slack signature verification failed: {e}")
        return {"statusCode": 401, "body": "Unauthorized"}
    except Exception as e:
        logger.error(f"Unexpected error: {e}", exc_info=True)
        return {"statusCode": 500, "body": "Internal Server Error"}
```

### 2. Message Processor Lambda

**責務**:
- SQSキューからメッセージを取得
- Bedrock Agent Runtime API (`invoke_agent`) を呼び出す
- エージェントの回答をSlackスレッドに返信する

**処理フロー**:
```python
import json
import logging
import os
import re

import boto3
from slack_sdk import WebClient

logger = logging.getLogger()
logger.setLevel(logging.INFO)

bedrock_agent_runtime = boto3.client("bedrock-agent-runtime")
secrets_client = boto3.client("secretsmanager")

AGENT_ID = os.environ["BEDROCK_AGENT_ID"]
AGENT_ALIAS_ID = os.environ["BEDROCK_AGENT_ALIAS_ID"]
SLACK_SECRET_ARN = os.environ["SLACK_SECRET_ARN"]


def get_secret(secret_arn: str) -> dict:
    """Secrets Managerからシークレットを取得する。"""
    response = secrets_client.get_secret_value(SecretId=secret_arn)
    return json.loads(response["SecretString"])


def extract_question(text: str) -> str:
    """Slackメンションを除去して質問テキストを抽出する。"""
    return re.sub(r"<@[A-Z0-9]+>", "", text).strip()


def collect_agent_response(response: dict) -> str:
    """Bedrock Agentのストリーミングレスポンスを結合する。"""
    completion = ""
    for event in response.get("completion", []):
        chunk = event.get("chunk", {})
        if "bytes" in chunk:
            completion += chunk["bytes"].decode("utf-8")
    return completion


def format_response(answer: str) -> str:
    """回答テキストをSlack向けにフォーマットする。"""
    if not answer:
        return "申し訳ございません。関連する情報が見つかりませんでした。質問を変えてお試しください。"
    return answer


def handler(event, context):
    """SQS batchItemFailuresパターンで部分失敗に対応する。

    失敗したレコードのみ再試行し、成功したレコードは再処理しない。
    Lambda Event Source MappingでreportBatchItemFailures=trueを設定すること。
    """
    slack_creds = get_secret(SLACK_SECRET_ARN)
    slack_client = WebClient(token=slack_creds["bot_token"])
    batch_item_failures = []

    for record in event["Records"]:
        slack_event = {}  # エラー時のfallback用に初期化
        try:
            message = json.loads(record["body"])
            slack_event = message.get("event", {})

            # 1. Bedrock Agent呼び出し
            session_id = slack_event.get("thread_ts") or slack_event.get("ts")
            response = bedrock_agent_runtime.invoke_agent(
                agentId=AGENT_ID,
                agentAliasId=AGENT_ALIAS_ID,
                sessionId=session_id,
                inputText=extract_question(slack_event.get("text", "")),
            )

            # 2. ストリーミングレスポンスを結合
            answer = collect_agent_response(response)

            # 3. Slackに返信
            slack_client.chat_postMessage(
                channel=slack_event["channel"],
                thread_ts=slack_event.get("thread_ts") or slack_event.get("ts"),
                text=format_response(answer),
            )
        except Exception as e:
            logger.error(f"Failed to process message: {e}", exc_info=True)
            # 失敗レコードをbatchItemFailuresに追加（このレコードのみ再試行される）
            batch_item_failures.append({"itemIdentifier": record["messageId"]})
            # slack_eventのchannel取得に失敗した場合はSlack返信をスキップ
            channel = slack_event.get("channel")
            if channel:
                slack_client.chat_postMessage(
                    channel=channel,
                    thread_ts=slack_event.get("thread_ts") or slack_event.get("ts"),
                    text="内部エラーが発生しました。管理者に連絡してください。",
                )

    return {"batchItemFailures": batch_item_failures}
```

### 3. Notion Sync Lambda

**責務**:
- EventBridge Schedulerで定期実行
- Notion公式API（notion-client SDK）経由でNotionページ・データベースを取得
- Markdown形式に変換してS3に同期

**処理フロー**:
```python
import json
import logging
import os
import random
import time

import boto3
from notion_client import Client as NotionClient

logger = logging.getLogger()
logger.setLevel(logging.INFO)

s3 = boto3.client("s3")
bedrock_agent = boto3.client("bedrock-agent")
secrets_client = boto3.client("secretsmanager")

DOCS_BUCKET = os.environ["DOCS_BUCKET"]
KB_ID = os.environ["KB_ID"]
DATA_SOURCE_ID = os.environ["DATA_SOURCE_ID"]
NOTION_SECRET_ARN = os.environ["NOTION_SECRET_ARN"]


def get_secret(secret_arn: str) -> str:
    """Secrets Managerからシークレット値を取得する。"""
    response = secrets_client.get_secret_value(SecretId=secret_arn)
    return json.loads(response["SecretString"])["token"]


def convert_blocks_to_markdown(blocks: dict) -> str:
    """NotionブロックのリストをMarkdown文字列に変換する。"""
    lines = []
    for block in blocks.get("results", []):
        block_type = block.get("type", "")
        if block_type == "paragraph":
            texts = block.get("paragraph", {}).get("rich_text", [])
            lines.append("".join(t.get("plain_text", "") for t in texts))
        elif block_type.startswith("heading_"):
            level = int(block_type[-1])
            texts = block.get(block_type, {}).get("rich_text", [])
            lines.append(f"{'#' * level} " + "".join(t.get("plain_text", "") for t in texts))
        elif block_type == "bulleted_list_item":
            texts = block.get("bulleted_list_item", {}).get("rich_text", [])
            lines.append("- " + "".join(t.get("plain_text", "") for t in texts))
        # 追加のブロックタイプは実装時に拡張
    return "\n\n".join(lines)


def fetch_all_pages(notion: NotionClient) -> list:
    """Notion APIのページング処理で全ページを取得する。

    Notion APIのレートリミット（3 req/sec）に対応するため、
    リクエスト間に適切な待機時間を設ける。
    """
    all_pages = []
    has_more = True
    next_cursor = None
    while has_more:
        kwargs = {"filter": {"property": "object", "value": "page"}}
        if next_cursor:
            kwargs["start_cursor"] = next_cursor
        results = notion.search(**kwargs)
        all_pages.extend(results["results"])
        has_more = results.get("has_more", False)
        next_cursor = results.get("next_cursor")
        if has_more:
            time.sleep(0.4)  # レートリミット対策（3 req/sec以下を維持）
    return all_pages


def call_notion_with_retry(func, *args, max_retries=3, **kwargs):
    """Notion API呼び出しを指数バックオフ付きリトライで実行する。"""
    for attempt in range(max_retries):
        try:
            result = func(*args, **kwargs)
            time.sleep(0.4)  # レートリミット対策（3 req/sec以下を維持）
            return result
        except Exception as e:
            if "rate_limited" in str(e).lower() or "429" in str(e):
                wait = 2 ** attempt + random.uniform(0, 1)
                logger.warning(f"Notion API rate limited, retrying in {wait:.1f}s")
                time.sleep(wait)
            else:
                raise
    raise Exception("Notion API max retries exceeded")


def handler(event, context):
    # 1. Notion APIトークン取得
    notion_token = get_secret(NOTION_SECRET_ARN)

    # 2. Notion公式SDKでページ一覧取得（ページング対応）
    notion = NotionClient(auth=notion_token)
    pages = fetch_all_pages(notion)

    synced_count = 0
    # 3. 各ページをMarkdownに変換してS3にアップロード
    # Notion APIレートリミット（3 req/sec）を超えないよう、直列処理で安全に実行
    for page in pages:
        page_id = page["id"]
        blocks = call_notion_with_retry(notion.blocks.children.list, block_id=page_id)
        markdown = convert_blocks_to_markdown(blocks)
        s3.put_object(
            Bucket=DOCS_BUCKET,
            Key=f"notion/{page_id}.md",
            Body=markdown.encode("utf-8"),
            ContentType="text/markdown; charset=utf-8",
        )
        synced_count += 1

    logger.info(f"Synced {synced_count} pages from Notion to S3")

    # 4. Bedrock KB データソース同期をトリガー
    bedrock_agent.start_ingestion_job(
        knowledgeBaseId=KB_ID,
        dataSourceId=DATA_SOURCE_ID,
    )

    return {"statusCode": 200, "synced_pages": synced_count}
```

## ユースケース図

### ユースケース1: Slackからの質問応答（RAG）

```mermaid
sequenceDiagram
    participant User as Slack User
    participant Slack as Slack API
    participant APIGW as API Gateway
    participant SlackLambda as Slack Handler
    participant SQS as SQS Queue
    participant Processor as Message Processor
    participant Agent as Bedrock Agent
    participant KB as Knowledge Base
    participant S3V as S3 Vectors

    User->>Slack: @bot How do I apply for paid leave?
    Slack->>APIGW: POST /slack/events
    APIGW->>SlackLambda: Forward event
    SlackLambda->>SlackLambda: Verify signature
    SlackLambda->>SQS: Send message
    SlackLambda-->>APIGW: 200 OK (warm: 500ms / cold start: 3-5s)
    SQS->>Processor: Receive message
    Processor->>Agent: invoke_agent(question)
    Agent->>KB: RAG retrieval
    KB->>S3V: Vector similarity search
    S3V-->>KB: Relevant chunks
    KB-->>Agent: Search results + context
    Agent-->>Processor: Answer + citations
    Processor->>Slack: chat.postMessage(thread reply)
    Slack-->>User: Display answer
```

### ユースケース2: Notion同期

```mermaid
sequenceDiagram
    participant EB as EventBridge
    participant Lambda as Notion Sync Lambda
    participant Notion as Notion API
    participant S3 as S3 Documents
    participant KB as Knowledge Base

    EB->>Lambda: Scheduled trigger (every 6 hours)
    Lambda->>Notion: List pages (via API)
    Notion-->>Lambda: Page list
    loop Each page
        Lambda->>Notion: Get page content
        Notion-->>Lambda: Page content
        Lambda->>Lambda: Convert to Markdown
        Lambda->>S3: PUT notion/{page_id}.md
    end
    Lambda->>KB: startIngestionJob
    KB->>S3: Read data source
    KB->>KB: Chunking + embedding generation
```

## API設計

### Slack Events API エンドポイント

```
POST /slack/events
```

**リクエスト（app_mention）**:
```json
{
  "type": "event_callback",
  "event": {
    "type": "app_mention",
    "user": "U1234567890",
    "text": "<@U_BOT_ID> 社内の有給申請の手順は？",
    "ts": "1234567890.123456",
    "channel": "C1234567890",
    "thread_ts": null
  }
}
```

**レスポンス**:
```json
{
  "statusCode": 200
}
```

## エラーハンドリング

### エラーの分類

| エラー種別 | HTTPステータス | ログレベル | CloudWatch Alarm | 処理 | ユーザーへの表示 |
|-----------|--------------|-----------|-----------------|------|-----------------|
| Slack署名検証失敗 | 401 | WARNING | なし（攻撃でない限り低頻度） | 401を返却、ログ記録 | （表示なし、リクエスト拒否） |
| Bedrock Agent タイムアウト | - | ERROR | あり（5分間で3回以上） | SQS DLQへ移動、最大3回リトライ | "回答の生成に時間がかかっています。しばらくお待ちください" |
| Bedrock Agent スロットリング | - | WARNING | あり（1分間で5回以上） | 指数バックオフ + ジッターでリトライ | "現在混み合っています。しばらくお待ちください" |
| Knowledge Base 検索失敗 | - | WARNING | なし（ユーザー操作で解決） | ログ記録、エラーメッセージ返信 | "申し訳ございません。関連する情報が見つかりませんでした。質問を変えてお試しください" |
| Lambda メモリ不足 | - | CRITICAL | あり（1回で即発報） | CloudWatch Alarm → SNS通知 | "内部エラーが発生しました。管理者に連絡してください" |
| Notion同期失敗 | - | ERROR | あり（2回連続失敗） | DLQ + CloudWatch Alarm → SNS通知 | （バックグラウンド処理のためユーザーに影響なし） |
| SQS メッセージ処理失敗 | - | ERROR | あり（DLQメッセージ数 > 0） | DLQへ移動（3回リトライ後） | "メッセージの処理に失敗しました" |
| Secrets Manager 取得失敗 | - | CRITICAL | あり（1回で即発報） | Lambda起動失敗、ログ記録 | "内部エラーが発生しました。管理者に連絡してください" |

### エラーハンドリングのベストプラクティス

[AWS Lambda Best Practices](https://docs.aws.amazon.com/lambda/latest/dg/best-practices.html) に基づく実装方針:

- **冪等性**: Powertools for AWS Lambda の Idempotency ユーティリティを使用し、Slackリトライによる重複処理を防止。DynamoDB Idempotency Storeに処理結果をキャッシュし、同一リクエストには保存済みレスポンスを返却（詳細はSlack Handlerコード例の `@idempotent` デコレータ参照）
- **構造化ログ**: `aws-lambda-powertools` の Logger を使用し、JSON形式の構造化ログを出力。`correlation_id`（event_ts）を全ログに付与して追跡可能にする
- **リトライ戦略**: 外部サービス呼び出し（Bedrock、Slack API）は指数バックオフ + ジッター（`base=2, max_retry=3`）でリトライ
- **SDK初期化**: boto3クライアント（SQS、Bedrock、S3）はハンドラ外で初期化し、実行環境の再利用でコールドスタートを最小化
- **タイムアウト設定**: 依存サービスのタイムアウトはLambdaタイムアウトより短く設定し、グレースフル終了を保証

## セキュリティ考慮事項

- **Slack署名検証**: 全リクエストでSlack Signing Secretによる署名検証を実施
- **Secrets Managerによるトークン管理**: Slack Bot Token、Notion APIキーは全てSecrets Managerで管理し、Lambda環境変数にはARNのみ設定
- **KMS暗号化**: S3バケット、S3 Vectors、Secrets Manager、SQSキューを全てKMS暗号化
- **IAM最小権限**: 各LambdaにはLambda関数が必要とする最小限の権限のみ付与
- **WAF**: API GatewayにWAF v2を適用（レートリミット、IP制限）
- **S3パブリックアクセスブロック**: 全バケットでBlock Public Access有効
- **CloudTrail**: Bedrock API、S3アクセス、Lambda呼び出しの監査ログ

## テスト戦略

### ユニットテスト
- Slack Handler Lambda: 署名検証ロジック、SQSメッセージフォーマット
- Message Processor Lambda: Bedrock Agentレスポンスのパース、Slack返信フォーマット
- Notion Sync Lambda: Markdown変換ロジック

### 統合テスト
- Slack Events API → Lambda → SQS のメッセージフロー
- SQS → Lambda → Bedrock Agent → Slack 返信フロー
- Notion API → S3 → Knowledge Base インジェスションフロー

### E2Eテスト
- Slackからメンションして回答が返ること（ナレッジベース回答）
- ナレッジベースに該当なしの場合、適切なエラーメッセージが返ること
- スレッド内での複数ターン対話が機能すること
