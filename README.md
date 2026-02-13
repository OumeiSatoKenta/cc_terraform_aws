# Bedrock Slack AI Assistant

Amazon Bedrock Agent と Knowledge Base (S3 Vectors) を活用した、Slack 上で動作する RAG ベースの AI アシスタント。全インフラを Terraform で管理するサーバーレス構成。

## アーキテクチャ

```
Slack  ──POST──▶  API Gateway  ──▶  Lambda (slack_handler)  ──▶  SQS
                  HTTP API          ・署名検証                      │
                                    ・URL Verification             │
                                    ・冪等性制御 (DynamoDB)         ▼
                                                             Lambda (message_processor)
                                                               ・Bedrock Agent 呼び出し
                                                               ・Slack スレッド返信
                                                                    │
                                                                    ▼
                                                             Bedrock Agent
                                                               ・Claude 4.5 Sonnet
                                                               ・Knowledge Base (S3 Vectors)
```

### 主要コンポーネント

| コンポーネント | 技術 | 役割 |
|---|---|---|
| API Gateway | HTTP API | Slack Events API のエンドポイント |
| slack_handler | Lambda (Python 3.12) | 署名検証、冪等性制御、SQS 送信 |
| message_processor | Lambda (Python 3.12) | Bedrock Agent 呼び出し、Slack 返信 |
| Bedrock Agent | Claude 4.5 Sonnet | RAG による質問応答 |
| Knowledge Base | S3 Vectors + Titan Embed v2 | ドキュメントのベクトル検索 |
| SQS + DLQ | Standard Queue | 非同期処理 (Slack 3 秒 ack 制約対応) |
| DynamoDB | Idempotency Store | Slack リトライによる重複処理防止 |

## 前提条件

- **AWS CLI** v2 (設定済み、適切な権限を持つプロファイル)
- **Terraform** >= 1.9
- **Python** >= 3.12
- **Slack App** (作成済み、Bot Token と Signing Secret を取得済み)

### 必要な AWS 権限

Terraform を実行する IAM ユーザー/ロールに以下のサービスへのアクセス権限が必要:

- S3, SQS, DynamoDB, Lambda, API Gateway, CloudWatch Logs
- Bedrock (Agent, Knowledge Base)
- S3 Vectors
- KMS, IAM, Secrets Manager

### Slack App の準備

1. https://api.slack.com/apps で Slack App を作成
2. **OAuth & Permissions** で以下の Bot Token Scopes を付与:
   - `app_mentions:read`
   - `chat:write`
3. ワークスペースにインストールし、**Bot User OAuth Token** (`xoxb-...`) を控える
4. **Basic Information** から **Signing Secret** を控える

> Event Subscriptions の設定はデプロイ後に行います (API Gateway の URL が必要なため)

## ディレクトリ構成

```
.
├── backend.tf                  # S3 リモートバックエンド設定
├── locals.tf                   # 共通ローカル変数
├── main.tf                     # モジュール呼び出し
├── outputs.tf                  # 出力値
├── providers.tf                # AWS Provider 設定
├── variables.tf                # 入力変数
├── versions.tf                 # Terraform / Provider バージョン制約
├── terraform.tfvars.example    # 変数値のサンプル
├── lambda/
│   ├── slack_handler/          # Slack イベント受信 Lambda
│   │   ├── index.py
│   │   └── requirements.txt
│   └── message_processor/      # Bedrock Agent 呼び出し Lambda
│       ├── index.py
│       └── requirements.txt
├── modules/
│   ├── security/               # KMS, IAM, Secrets Manager
│   ├── bedrock-knowledge-base/ # S3, S3 Vectors, KB, Data Source
│   ├── bedrock-agent/          # Bedrock Agent, Alias, KB 関連付け
│   └── slack-integration/      # SQS, DynamoDB, API GW, Lambda, CloudWatch
└── tests/
    ├── conftest.py
    ├── requirements-test.txt
    └── unit/
        ├── test_slack_handler.py
        └── test_message_processor.py
```

## デプロイ手順

### Step 1: tfstate 用 S3 バケットの作成

Terraform の状態ファイルを保存する S3 バケットを事前に作成します。

```bash
# バケット作成
aws s3 mb s3://bedrock-slack-assistant-terraform-state --region us-east-1

# バージョニング有効化 (誤操作からの復旧用)
aws s3api put-bucket-versioning \
  --bucket bedrock-slack-assistant-terraform-state \
  --versioning-configuration Status=Enabled

# 暗号化の有効化
aws s3api put-bucket-encryption \
  --bucket bedrock-slack-assistant-terraform-state \
  --server-side-encryption-configuration '{
    "Rules": [
      {
        "ApplyServerSideEncryptionByDefault": {
          "SSEAlgorithm": "AES256"
        },
        "BucketKeyEnabled": true
      }
    ]
  }'

# パブリックアクセスブロック
aws s3api put-public-access-block \
  --bucket bedrock-slack-assistant-terraform-state \
  --public-access-block-configuration '{
    "BlockPublicAcls": true,
    "IgnorePublicAcls": true,
    "BlockPublicPolicy": true,
    "RestrictPublicBuckets": true
  }'
```

> **Note**: `backend.tf` の `bucket` 名を変更した場合は、上記コマンドのバケット名も合わせて変更してください。

### Step 2: 変数ファイルの作成

```bash
cp terraform.tfvars.example terraform.tfvars
```

`terraform.tfvars` を編集:

```hcl
region       = "us-east-1"
project_name = "bedrock-slack-assistant"
environment  = "dev"
alarm_email  = "your-email@example.com"  # CloudWatch Alarm 通知先 (空文字で無効)
```

### Step 3: Lambda 依存関係のインストール

Lambda 関数の Python パッケージを各ソースディレクトリにインストールします。

```bash
pip install -r lambda/slack_handler/requirements.txt \
  -t lambda/slack_handler/ --upgrade

pip install -r lambda/message_processor/requirements.txt \
  -t lambda/message_processor/ --upgrade
```

### Step 4: Terraform 初期化とデプロイ

```bash
# 初期化
terraform init

# 実行計画の確認
terraform plan

# デプロイ
terraform apply
```

デプロイ完了後、以下の出力値を確認:

```bash
terraform output
```

出力例:

```
api_endpoint                   = "https://xxxxxxxxxx.execute-api.us-east-1.amazonaws.com"
agent_id                       = "XXXXXXXXXX"
agent_alias_id                 = "XXXXXXXXXX"
knowledge_base_id              = "XXXXXXXXXX"
docs_bucket_name               = "bedrock-slack-assistant-knowledge-docs-dev"
slack_handler_function_name    = "bedrock-slack-assistant-slack-handler"
message_processor_function_name = "bedrock-slack-assistant-message-processor"
```

### Step 5: Secrets Manager にシークレット値を登録

Terraform はシークレットの**箱**のみを作成します。Bot Token と Signing Secret の値は AWS CLI で登録します。

```bash
aws secretsmanager put-secret-value \
  --secret-id bedrock-slack-assistant-slack \
  --secret-string '{
    "bot_token": "xoxb-your-bot-token-here",
    "signing_secret": "your-signing-secret-here"
  }'
```

登録値の確認:

```bash
aws secretsmanager get-secret-value \
  --secret-id bedrock-slack-assistant-slack \
  --query 'SecretString' --output text | python3 -m json.tool
```

> **重要**: シークレット値は Terraform の state ファイルに含めないために、意図的に Terraform 管理外としています。値の更新は常に AWS CLI または AWS Console で行ってください。

### Step 6: Knowledge Base にドキュメントをアップロード

RAG の検索対象となるドキュメントを S3 にアップロードし、Knowledge Base を同期します。

**対応ファイル形式**: PDF, Markdown (.md), テキスト (.txt), HTML, CSV, DOC/DOCX, XLS/XLSX
**非対応ファイル形式**: `.pptx` 等は非対応。PDF に変換してからアップロードしてください。

```bash
# ドキュメントのアップロード
aws s3 cp ./your-documents/ \
  s3://$(terraform output -raw docs_bucket_name)/ \
  --recursive

# Knowledge Base の同期 (ベクトル化)
aws bedrock-agent start-ingestion-job \
  --knowledge-base-id $(terraform output -raw knowledge_base_id) \
  --data-source-id $(terraform output -raw data_source_id 2>/dev/null || echo "DATA_SOURCE_IDをコンソールで確認")
```

> Data Source ID は `terraform output` に含まれていない場合、AWS コンソール > Bedrock > Knowledge bases から確認してください。

### Step 7: Slack App の Event Subscriptions 設定

1. https://api.slack.com/apps で作成した Slack App を開く
2. **Event Subscriptions** を有効化
3. **Request URL** に以下を入力:
   ```
   https://xxxxxxxxxx.execute-api.us-east-1.amazonaws.com/slack/events
   ```
   (`terraform output api_endpoint` の値 + `/slack/events`)
4. URL Verification が成功することを確認
5. **Subscribe to bot events** で `app_mention` を追加
6. **Save Changes** → ワークスペースに再インストール

### Step 8: 動作確認

Slack のチャンネルに Bot を招待し、メンションで質問:

```
@your-bot-name ドキュメントについて教えてください
```

Bot がスレッドで回答すれば成功です。

## テスト

### ユニットテスト

```bash
pip install -r tests/requirements-test.txt
pytest tests/unit/ -v
```

### フォーマット・検証

```bash
terraform fmt -check -recursive
terraform validate
```

## 運用

### ログの確認

```bash
# slack_handler のログ
aws logs tail /aws/lambda/bedrock-slack-assistant-slack-handler --follow

# message_processor のログ
aws logs tail /aws/lambda/bedrock-slack-assistant-message-processor --follow
```

### DLQ メッセージの確認

処理失敗メッセージが DLQ に入った場合:

```bash
# DLQ のメッセージ数確認
aws sqs get-queue-attributes \
  --queue-url https://sqs.us-east-1.amazonaws.com/$(aws sts get-caller-identity --query Account --output text)/bedrock-slack-assistant-dlq \
  --attribute-names ApproximateNumberOfMessages

# メッセージの確認 (受信)
aws sqs receive-message \
  --queue-url https://sqs.us-east-1.amazonaws.com/$(aws sts get-caller-identity --query Account --output text)/bedrock-slack-assistant-dlq \
  --max-number-of-messages 10
```

### シークレットの更新

Slack Bot Token や Signing Secret をローテーションする場合:

```bash
aws secretsmanager put-secret-value \
  --secret-id bedrock-slack-assistant-slack \
  --secret-string '{
    "bot_token": "xoxb-new-bot-token",
    "signing_secret": "new-signing-secret"
  }'
```

> Lambda 関数は次回の呼び出し時（コールドスタート時）に新しい値を取得します。即時反映が必要な場合は Lambda 関数を再デプロイしてください。

### リソースの削除

```bash
# 全リソースの削除
terraform destroy

# tfstate 用バケットの削除 (必要に応じて)
aws s3 rb s3://bedrock-slack-assistant-terraform-state --force
```

> **注意**: S3 ドキュメントバケットにファイルが残っている場合、`terraform destroy` が失敗します。先にバケットを空にしてください:
> ```bash
> aws s3 rm s3://$(terraform output -raw docs_bucket_name) --recursive
> ```

## 変数一覧

| 変数名 | 説明 | デフォルト値 |
|---|---|---|
| `region` | AWS リージョン | `us-east-1` |
| `project_name` | リソース名のプレフィックス | `bedrock-slack-assistant` |
| `environment` | 環境名 (dev/staging/prod) | `dev` |
| `alarm_email` | CloudWatch Alarm 通知先メール | `""` (無効) |

## 出力値一覧

| 出力名 | 説明 |
|---|---|
| `api_endpoint` | Slack Events API のエンドポイント URL |
| `agent_id` | Bedrock Agent ID |
| `agent_alias_id` | Bedrock Agent Alias ID |
| `knowledge_base_id` | Bedrock Knowledge Base ID |
| `docs_bucket_name` | ドキュメントアップロード先の S3 バケット名 |
| `slack_handler_function_name` | Slack Handler Lambda 関数名 |
| `message_processor_function_name` | Message Processor Lambda 関数名 |
