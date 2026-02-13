# 技術仕様書 (Architecture Design Document)

## テクノロジースタック

### 言語・ランタイム

| 技術 | バージョン | 選定理由 |
|------|-----------|---------|
| Python | 3.12 | Lambda最新対応、Slack Bolt公式サポート、Bedrock SDK対応 |
| Terraform | >= 1.9 | AWS Provider最新版でBedrock/S3 Vectorsリソース対応 |
| HCL | 2.0 | Terraformの宣言的設定言語 |

### AWSサービス

| サービス | 用途 | 選定理由 |
|---------|------|----------|
| Amazon Bedrock Agent | AIエージェントオーケストレーション | マネージド、KB連携、サーバーレス |
| Amazon Bedrock Knowledge Base | RAG検索 | S3 Vectors直接連携、マネージドチャンキング・埋め込み |
| Amazon S3 Vectors | ベクトルデータベース | サーバーレス、低コスト、Bedrock KBネイティブ連携 |
| Anthropic Claude 4.5 Sonnet | Foundation Model (推論プロファイル `us.anthropic.claude-sonnet-4-5-20250929-v1:0` 経由) | 高品質な日本語応答、ツール使用対応。オンデマンドスループット非対応のため推論プロファイル必須 |
| Amazon Titan Embed Text v2 | Embedding Model | Bedrockネイティブ、多言語対応、512次元（本プロジェクト設定） |
| AWS Lambda | コンピュート | サーバーレス、イベント駆動、従量課金 |
| Amazon API Gateway (HTTP) | API公開 | サーバーレス、Lambda統合、低レイテンシ |
| Amazon SQS | メッセージキュー | サーバーレス、DLQ対応、Lambda連携 |
| AWS Secrets Manager | シークレット管理 | KMS暗号化、自動ローテーション対応 |
| AWS KMS | 暗号鍵管理 | マネージド、自動ローテーション |
| AWS WAF v2 | API保護 | レートリミット、IP制限、マネージドルール |
| Amazon CloudWatch | 監視・ログ | Lambda統合、メトリクス、アラーム |
| AWS CloudTrail | 監査ログ | API呼び出し記録、コンプライアンス |
| Amazon EventBridge | スケジューラ | サーバーレス、cron/rate式対応 |
| Amazon S3 | オブジェクトストレージ | ドキュメント格納、低コスト、高可用性 |

### 外部ライブラリ（Lambda層）

| ライブラリ | バージョン | 用途 | 選定理由 |
|-----------|-----------|------|----------|
| slack_bolt | >= 1.20 | Slack App SDK | 公式SDK、AWS Lambda対応、署名検証組み込み |
| boto3 | Lambda同梱 | AWS SDK | Lambda組み込み、全AWSサービスアクセス |

## アーキテクチャパターン

### 完全サーバーレスイベント駆動アーキテクチャ

```
┌─────────────────────────────────────────────────────────────────┐
│                    完全サーバーレス構成                            │
├─────────────────────────────────────────────────────────────────┤
│                                                                 │
│  [外部トリガー]                                                   │
│   Slack Events API / EventBridge Scheduler                      │
│       │                                                         │
│       ▼                                                         │
│  ┌─────────────────┐                                            │
│  │  WAF + API GW   │  ← APIレイヤー（入口保護）                    │
│  └────────┬────────┘                                            │
│           ▼                                                     │
│  ┌─────────────────┐   ┌──────────┐                             │
│  │  Lambda (Ack)   │──▶│  SQS     │  ← 非同期デカップリング       │
│  └─────────────────┘   └────┬─────┘                             │
│                             ▼                                   │
│  ┌─────────────────────────────────────────────────┐            │
│  │  Lambda (Processor)                              │            │
│  │   ├─▶ Bedrock Agent (Claude 4.5 Sonnet)         │            │
│  │   │    └─▶ Knowledge Base ─▶ S3 Vectors         │            │
│  │   └─▶ Slack Web API (返信)                       │            │
│  └─────────────────────────────────────────────────┘            │
│                                                                 │
│  ┌─────────────────────────────────────────────────┐            │
│  │  バックグラウンド同期                               │            │
│  │   EventBridge ─▶ Lambda (Notion Sync)            │            │
│  │    └─▶ Notion API ─▶ S3 ─▶ KB Ingestion         │            │
│  └─────────────────────────────────────────────────┘            │
│                                                                 │
│  [横断関心事]                                                    │
│   KMS暗号化 / Secrets Manager / IAM / CloudTrail / CloudWatch   │
│                                                                 │
└─────────────────────────────────────────────────────────────────┘
```

**設計原則**:
- **イベント駆動**: 全処理がイベント（Slack Event, SQSメッセージ, EventBridgeスケジュール）で起動
- **非同期デカップリング**: SQSによりSlack ack応答とAgent処理を分離（3秒ルール対応）
- **ゼロ常時稼働**: EC2/ECS/Fargateは一切不使用、全コンピュートがLambda
- **マネージドサービス優先**: ベクトルDB、AI推論、キュー、API管理は全てAWSマネージドサービス

### レイヤー責務

| レイヤー | 責務 | コンポーネント |
|---------|------|--------------|
| APIレイヤー | 入口保護・ルーティング | WAF, API Gateway |
| コンピュートレイヤー | ビジネスロジック実行 | Lambda x 3 |
| AIレイヤー | 質問応答・RAG | Bedrock Agent, KB |
| ストレージレイヤー | データ永続化 | S3, S3 Vectors |
| セキュリティレイヤー | 暗号化・認証・監査 | KMS, Secrets Manager, IAM, CloudTrail |
| 同期レイヤー | 外部データ取り込み | EventBridge, Notion Sync Lambda |

## データ永続化戦略

### ストレージ方式

| データ種別 | ストレージ | フォーマット | 暗号化 | 理由 |
|-----------|----------|-------------|--------|------|
| 社内ドキュメント | S3 | PDF, Markdown, TXT | KMS (SSE-KMS) | Bedrock KBデータソースとして直接利用 |
| Notion同期データ | S3 (notion/ prefix) | Markdown | KMS (SSE-KMS) | Notion APIからのエクスポートデータ |
| ベクトル埋め込み | S3 Vectors | float32 (non-filterable: `AMAZON_BEDROCK_TEXT`, `AMAZON_BEDROCK_METADATA`) | KMS | サーバーレスベクトルDB、Bedrock KB用メタデータはnon-filterable必須 |
| シークレット | Secrets Manager | JSON | KMS | 自動ローテーション対応 |
| ログ | CloudWatch Logs | テキスト | デフォルト暗号化 | Lambda自動連携 |
| 監査ログ | CloudTrail → S3 | JSON | KMS | コンプライアンス要件 |

### S3 Vectors 設計

```hcl
# --- modules/bedrock-knowledge-base/main.tf ---

# Vector Bucket
resource "aws_s3vectors_vector_bucket" "main" {
  vector_bucket_name = "${var.project_name}-kb-vectors"
  encryption_configuration {
    sse_type    = "aws:kms"
    kms_key_arn = var.kms_key_arn
  }
}

# Vector Index
resource "aws_s3vectors_index" "main" {
  vector_bucket_name = aws_s3vectors_vector_bucket.main.vector_bucket_name
  index_name         = "knowledge-base-index"

  data_type       = "float32"
  dimension       = 512         # Titan Embed Text v2（デフォルト1024、コストと精度のバランスで512を明示指定）
  distance_metric = "cosine"    # テキスト類似検索に最適

  # Bedrock KB が格納するテキストチャンクとメタデータを non-filterable に設定。
  # デフォルトでは全メタデータが filterable（2048バイト上限）のため、
  # テキストチャンクが上限を超えてインジェスション失敗する。
  metadata_configuration {
    non_filterable_metadata_keys = [
      "AMAZON_BEDROCK_TEXT",      # ドキュメントから抽出されたテキストチャンク
      "AMAZON_BEDROCK_METADATA",  # Bedrock が管理するソース帰属用メタデータ
    ]
  }
}

# Knowledge Base
resource "aws_bedrockagent_knowledge_base" "main" {
  name     = "${var.project_name}-kb"
  role_arn = var.kb_role_arn

  knowledge_base_configuration {
    type = "VECTOR"
    vector_knowledge_base_configuration {
      embedding_model_arn = "arn:aws:bedrock:${var.region}::foundation-model/amazon.titan-embed-text-v2:0"
      embedding_model_configuration {
        bedrock_embedding_model_configuration {
          dimensions = 512  # Vector Indexのdimensionと一致させること
        }
      }
    }
  }

  storage_configuration {
    type = "S3_VECTORS"
    s3_vectors_configuration {
      vector_bucket_arn = aws_s3vectors_vector_bucket.main.arn
      index_name        = aws_s3vectors_index.main.index_name
    }
  }
}
```

### 冪等性（Idempotency）設計

Slackは3秒以内にack応答がない場合、最大3回リトライを送信する。コールドスタート時にこの制約を超過する可能性があるため、Powertools for AWS Lambda の Idempotency ユーティリティを使用して重複処理を防止する。

**DynamoDB Idempotency Store**:

```hcl
# --- modules/slack-integration/main.tf ---

resource "aws_dynamodb_table" "idempotency" {
  name         = "${var.project_name}-idempotency"
  billing_mode = "PAY_PER_REQUEST"
  hash_key     = "id"

  attribute {
    name = "id"
    type = "S"
  }

  ttl {
    attribute_name = "expiration"
    enabled        = true
  }

  server_side_encryption {
    enabled     = true
    kms_key_arn = var.kms_key_arn
  }

  point_in_time_recovery {
    enabled = true
  }

  tags = var.tags
}
```

| 項目 | 値 | 理由 |
|------|-----|------|
| パーティションキー | `id` (String) | Powertoolsが自動設定するハッシュキー |
| TTL属性 | `expiration` | Powertoolsが自動設定。期限切れレコードの自動削除 |
| 課金モデル | PAY_PER_REQUEST | 低頻度アクセス（Slackリトライ時のみ書き込み） |
| 暗号化 | KMS (CMK) | プロジェクト共通のKMS鍵で暗号化 |
| 冪等性保証期間 | 300秒 | Slackリトライ間隔（数秒〜60秒）を十分カバー |

## パフォーマンス要件

### レスポンスタイム

| 操作 | 目標時間 | 測定環境 |
|------|---------|---------|
| Slack ack応答（ウォーム時） | 500ms以内 | API Gateway → Lambda |
| Slack ack応答（コールドスタート時） | 3-5秒 | API Gateway → Lambda（Slackリトライで自動復旧、冪等性で重複防止） |
| Bedrock Agent RAG回答 | 15秒以内 | Agent → KB → S3 Vectors |
| Notion同期（100ページ） | 15分以内 | Lambda → Notion API → S3 |
| KB インジェスション | 30分以内 | S3 → Chunking → Embedding → S3 Vectors |

### Lambda設定

| Lambda関数 | メモリ | タイムアウト | 同時実行数上限 |
|-----------|--------|-----------|--------------|
| Slack Handler | 256 MB | 10秒 | 100 |
| Message Processor | 512 MB | 120秒 | 50 |
| Notion Sync | 512 MB | 900秒 | 1 |

## セキュリティアーキテクチャ

### 暗号化戦略

```
┌──────────────────────────────────────────┐
│           KMS カスタマーマネージドキー         │
│           (自動ローテーション: 有効)          │
├──────────────────────────────────────────┤
│                                          │
│  保管時暗号化 (Encryption at Rest)         │
│  ├─ S3 Bucket: SSE-KMS                   │
│  ├─ S3 Vectors: aws:kms                  │
│  ├─ Secrets Manager: KMS暗号化            │
│  ├─ SQS: SSE-KMS                         │
│  ├─ CloudWatch Logs: KMS暗号化            │
│  └─ Bedrock Agent: customer_encryption    │
│                                          │
│  転送時暗号化 (Encryption in Transit)      │
│  ├─ API Gateway: TLS 1.2+               │
│  ├─ Slack API: HTTPS only               │
│  ├─ AWS API: TLS 1.2+                   │
│  └─ Notion API: HTTPS only              │
│                                          │
└──────────────────────────────────────────┘
```

### KMSキーポリシー

KMSキーには以下のサービスプリンシパルへのアクセス許可が必要:

| サービスプリンシパル | 用途 | 必要なアクション |
|---|---|---|
| `bedrock.amazonaws.com` | Bedrock Agent / Knowledge Base の暗号化 | Decrypt, DescribeKey, Encrypt, GenerateDataKey*, ReEncrypt* |
| `indexing.s3vectors.amazonaws.com` | S3 Vectors の非同期インデックス構築 | Decrypt, DescribeKey, Encrypt, GenerateDataKey*, ReEncrypt* |
| `logs.{region}.amazonaws.com` | CloudWatch Logs の暗号化 | Decrypt, DescribeKey, Encrypt, GenerateDataKey*, ReEncrypt* |

> **注**: `indexing.s3vectors.amazonaws.com` はS3 Vectorsインデックス作成時に必須。この許可がないと `CreateIndex` が `AccessDeniedException` で失敗する。

### IAMロール設計

| ロール | 信頼ポリシー | 権限 |
|-------|------------|------|
| Bedrock Agent実行ロール | bedrock.amazonaws.com (SourceAccount条件付き) | InvokeModel, Lambda:InvokeFunction |
| Knowledge Base実行ロール | bedrock.amazonaws.com (SourceAccount条件付き) | InvokeModel (Embedding), S3:GetObject, S3Vectors APIアクセス |
| Lambda実行ロール (Slack Handler) | lambda.amazonaws.com | SQS:SendMessage, SecretsManager:GetSecretValue, KMS:Decrypt/GenerateDataKey, CloudWatch:PutLogEvents |
| Lambda実行ロール (Processor) | lambda.amazonaws.com | Bedrock:InvokeAgent, SecretsManager:GetSecretValue, KMS:Decrypt/GenerateDataKey, CloudWatch:PutLogEvents |
| Lambda実行ロール (Notion Sync) | lambda.amazonaws.com | S3:PutObject, Bedrock:StartIngestionJob, SecretsManager:GetSecretValue, KMS:Decrypt/GenerateDataKey |

### IAMポリシー例

> **注**: 以下のJSONポリシー内の `${account_id}`, `${project_name}`, `${kms_key_id}`, `${agent_id}`, `${alias_id}`, `${kb_id}` はTerraform実装時に実際の値（`data.aws_caller_identity.current.account_id`, `var.project_name`, `aws_kms_key.main.key_id` 等）に置き換えること。設計書では可読性のためプレースホルダで記載している。ARNの `${account_id}` は最小権限の原則に従い、必ず自アカウントIDに制限すること。

#### Lambda実行ロール（Slack Handler）
```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Sid": "SQSSendMessage",
      "Effect": "Allow",
      "Action": ["sqs:SendMessage"],
      "Resource": "arn:aws:sqs:us-east-1:${account_id}:${project_name}-queue"
    },
    {
      "Sid": "SecretsManagerRead",
      "Effect": "Allow",
      "Action": ["secretsmanager:GetSecretValue"],
      "Resource": "arn:aws:secretsmanager:us-east-1:${account_id}:secret:${project_name}-slack-*"
    },
    {
      "Sid": "KMSAccess",
      "Effect": "Allow",
      "Action": ["kms:Decrypt", "kms:GenerateDataKey"],
      "Resource": "arn:aws:kms:us-east-1:${account_id}:key/${kms_key_id}"
    },
    {
      "Sid": "CloudWatchLogs",
      "Effect": "Allow",
      "Action": ["logs:CreateLogGroup", "logs:CreateLogStream", "logs:PutLogEvents"],
      "Resource": "arn:aws:logs:us-east-1:${account_id}:log-group:/aws/lambda/${project_name}-slack-handler:*"
    }
  ]
}
```

#### Lambda実行ロール（Message Processor）
```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Sid": "BedrockInvokeAgent",
      "Effect": "Allow",
      "Action": ["bedrock:InvokeAgent"],
      "Resource": "arn:aws:bedrock:us-east-1:${account_id}:agent-alias/${agent_id}/${alias_id}"
    },
    {
      "Sid": "SecretsManagerRead",
      "Effect": "Allow",
      "Action": ["secretsmanager:GetSecretValue"],
      "Resource": "arn:aws:secretsmanager:us-east-1:${account_id}:secret:${project_name}-slack-*"
    },
    {
      "Sid": "KMSAccess",
      "Effect": "Allow",
      "Action": ["kms:Decrypt", "kms:GenerateDataKey"],
      "Resource": "arn:aws:kms:us-east-1:${account_id}:key/${kms_key_id}"
    },
    {
      "Sid": "CloudWatchLogs",
      "Effect": "Allow",
      "Action": ["logs:CreateLogGroup", "logs:CreateLogStream", "logs:PutLogEvents"],
      "Resource": "arn:aws:logs:us-east-1:${account_id}:log-group:/aws/lambda/${project_name}-message-processor:*"
    }
  ]
}
```

#### Lambda実行ロール（Notion Sync）
```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Sid": "S3PutDocuments",
      "Effect": "Allow",
      "Action": ["s3:PutObject"],
      "Resource": "arn:aws:s3:::${project_name}-knowledge-docs/notion/*"
    },
    {
      "Sid": "BedrockIngestion",
      "Effect": "Allow",
      "Action": ["bedrock:StartIngestionJob"],
      "Resource": "arn:aws:bedrock:us-east-1:${account_id}:knowledge-base/${kb_id}"
    },
    {
      "Sid": "SecretsManagerRead",
      "Effect": "Allow",
      "Action": ["secretsmanager:GetSecretValue"],
      "Resource": "arn:aws:secretsmanager:us-east-1:${account_id}:secret:${project_name}-notion-*"
    },
    {
      "Sid": "KMSAccess",
      "Effect": "Allow",
      "Action": ["kms:Decrypt", "kms:GenerateDataKey"],
      "Resource": "arn:aws:kms:us-east-1:${account_id}:key/${kms_key_id}"
    },
    {
      "Sid": "CloudWatchLogs",
      "Effect": "Allow",
      "Action": ["logs:CreateLogGroup", "logs:CreateLogStream", "logs:PutLogEvents"],
      "Resource": "arn:aws:logs:us-east-1:${account_id}:log-group:/aws/lambda/${project_name}-notion-sync:*"
    }
  ]
}
```

### WAF設計

| ルール | 設定 |
|-------|------|
| レートリミット | 1000 req/5min per IP |
| AWS マネージドルール | AWSManagedRulesCommonRuleSet |
| IP制限 (オプション) | 社内IP範囲のみ許可 |

```hcl
# --- modules/slack-integration/main.tf ---

resource "aws_wafv2_web_acl" "api_gateway" {
  name  = "${var.project_name}-waf-${var.environment}"
  scope = "REGIONAL"

  default_action {
    allow {}
  }

  rule {
    name     = "RateLimitRule"
    priority = 1
    action {
      block {}
    }
    statement {
      rate_based_statement {
        limit              = 1000
        aggregate_key_type = "IP"
      }
    }
    visibility_config {
      cloudwatch_metrics_enabled = true
      metric_name                = "${var.project_name}-rate-limit"
      sampled_requests_enabled   = true
    }
  }

  rule {
    name     = "AWSManagedRulesCommonRuleSet"
    priority = 2
    override_action {
      none {}
    }
    statement {
      managed_rule_group_statement {
        vendor_name = "AWS"
        name        = "AWSManagedRulesCommonRuleSet"
      }
    }
    visibility_config {
      cloudwatch_metrics_enabled = true
      metric_name                = "${var.project_name}-common-rules"
      sampled_requests_enabled   = true
    }
  }

  visibility_config {
    cloudwatch_metrics_enabled = true
    metric_name                = "${var.project_name}-waf"
    sampled_requests_enabled   = true
  }

  tags = var.tags
}

resource "aws_wafv2_web_acl_association" "api_gateway" {
  resource_arn = aws_apigatewayv2_stage.main.arn
  web_acl_arn  = aws_wafv2_web_acl.api_gateway.arn
}
```

## スケーラビリティ設計

### 自動スケーリング

| コンポーネント | スケーリング方式 | 上限 |
|--------------|----------------|------|
| Lambda | 自動（同時実行数制限） | 100（調整可能） |
| SQS | 自動（無制限） | - |
| API Gateway | 自動（スロットリング設定可能） | 10,000 req/sec |
| S3 Vectors | マネージド | - |
| Bedrock Agent | マネージド（リージョンクォータ） | リージョン依存 |

### データ増加への対応

- **S3 Vectors**: マネージドスケーリング、インデックスサイズに応じて自動拡張
- **S3ドキュメント**: 事実上無制限、ライフサイクルポリシーで古いデータアーカイブ
- **SQS**: メッセージ保持期間設定（デフォルト4日）

## テスト戦略

### ユニットテスト
- **フレームワーク**: pytest
- **対象**: 各Lambda関数のビジネスロジック（署名検証、メッセージパース、レスポンスフォーマット）
- **カバレッジ目標**: 80%
- **モック**: boto3 (moto)、Slack API (slack_sdk.web.MockWebClient)

### 統合テスト
- **方法**: LocalStack + pytest
- **対象**: Lambda → SQS → Lambda のメッセージフロー、S3 → Bedrock KB連携

### E2Eテスト
- **方法**: Slack テスト用ワークスペースでの手動テスト
- **シナリオ**: メンション → 回答返信、KB検索結果なし時の応答、スレッド対話

## 技術的制約

### Bedrockリージョン制約
- Bedrock AgentとS3 Vectorsは対応リージョンが限定される
- **推奨リージョン**: `us-east-1` (N. Virginia)
  - Claude 4.5 Sonnet/Haiku: 対応済み
  - S3 Vectors: 対応済み（2025年12月GA）
  - Bedrock Agent: 対応済み
- **代替リージョン**: `us-west-2` (Oregon) — 同様に対応確認済み
- 確認方法: AWS Bedrock コンソールの「Model access」ページでリージョン別の利用可否を確認

### Slack制約
- Events API: 3秒以内にack推奨。超過時はSlackが最大3回リトライする → SQS非同期パターン + 冪等性チェック（event_ts重複排除）で対応
- メッセージサイズ: 40,000文字制限 → 長い回答は分割送信
- レートリミット: Tier 3で約50 req/min

### Lambda制約
- 最大実行時間: 15分（Notion Sync用に900秒設定）
- ペイロードサイズ: 6MB（SQSメッセージは256KB）
- コールドスタート: Python 3.12 + 追加レイヤーで3-5秒程度

## モニタリング設計

[AWS Lambda Best Practices - Metrics and alarms](https://docs.aws.amazon.com/lambda/latest/dg/best-practices.html) および各サービスのCloudWatchメトリクスドキュメントに基づく設計。

### CloudWatch アラーム定義

| # | 対象 | メトリクス | 統計 | 期間 | 閾値 | 比較演算子 | 評価期間 | アクション |
|---|------|----------|------|------|------|-----------|---------|----------|
| 1 | Slack Handler Lambda | `Errors` | Sum | 1分 | 1 | ≥ | 3/5回 | SNS通知 |
| 2 | Slack Handler Lambda | `Duration` | p95 | 5分 | 8,000ms | ≥ | 2/2回 | SNS通知 |
| 3 | Slack Handler Lambda | `Throttles` | Sum | 1分 | 1 | ≥ | 3/5回 | SNS通知 |
| 4 | Message Processor Lambda | `Errors` | Sum | 1分 | 1 | ≥ | 2/5回 | SNS通知 |
| 5 | Message Processor Lambda | `Duration` | p95 | 5分 | 100,000ms | ≥ | 2/2回 | SNS通知 |
| 6 | Notion Sync Lambda | `Errors` | Sum | 1分 | 1 | ≥ | 1/1回 | SNS通知 |
| 7 | SQS DLQ | `ApproximateNumberOfMessagesVisible` | Sum | 1分 | 1 | ≥ | 1/1回 | SNS通知 |
| 8 | SQS Main Queue | `ApproximateAgeOfOldestMessage` | Max | 5分 | 300秒 | ≥ | 2/2回 | SNS通知 |
| 9 | API Gateway | `5xx` | Sum | 1分 | 5 | ≥ | 3/5回 | SNS通知 |
| 10 | API Gateway | `Latency` | p95 | 5分 | 10,000ms | ≥ | 3/3回 | SNS通知 |

> **設計根拠**:
> - Lambda Errors: [AWS Lambda メトリクス](https://docs.aws.amazon.com/lambda/latest/dg/monitoring-metrics-types.html) の `Errors` メトリクスを `Sum` 統計で監視。一時的なスパイクを除外するため3/5回（5データポイント中3回以上）の評価期間を使用
> - DLQ: [SQS DLQアラーム](https://docs.aws.amazon.com/AWSSimpleQueueService/latest/SQSDeveloperGuide/dead-letter-queues-alarms-cloudwatch.html) の推奨に従い、`ApproximateNumberOfMessagesVisible` ≥ 1で即時通知
> - API Gateway: [HTTP API メトリクス](https://docs.aws.amazon.com/apigateway/latest/developerguide/http-api-metrics.html) の `5xx`, `Latency` を監視
> - Duration: p95統計で外れ値を除外しつつ、Slack 3秒ack制約（Handler）とLambdaタイムアウト（Processor 120秒）に対するバッファを確保

### SNS通知先

```hcl
# --- modules/monitoring/main.tf ---

resource "aws_sns_topic" "alarm_notifications" {
  name              = "${var.project_name}-alarm-notifications"
  kms_master_key_id = var.kms_key_arn

  tags = var.tags
}

resource "aws_sns_topic_subscription" "email" {
  topic_arn = aws_sns_topic.alarm_notifications.arn
  protocol  = "email"
  endpoint  = var.alarm_email
}
```

### CloudWatch Dashboard 構成

```
┌─────────────────────────────────────────────────────────┐
│  Bedrock Slack Assistant - Operations Dashboard         │
├─────────────────────────┬───────────────────────────────┤
│ Lambda Invocations      │ Lambda Errors (3 functions)   │
│ (全3関数、Sum/1min)      │ (Sum/1min, 関数別)            │
├─────────────────────────┼───────────────────────────────┤
│ Lambda Duration         │ Lambda ConcurrentExecutions   │
│ (p50/p95/p99, 関数別)    │ (Max, 予約同時実行数との比較)   │
├─────────────────────────┼───────────────────────────────┤
│ SQS Messages            │ SQS DLQ Messages              │
│ (Sent/Received/Deleted) │ (ApproximateNumberVisible)    │
├─────────────────────────┼───────────────────────────────┤
│ API Gateway 5xx/4xx     │ API Gateway Latency           │
│ (Sum/1min)              │ (p50/p95/p99)                 │
└─────────────────────────┴───────────────────────────────┘
```

### DLQ対応フロー

DLQにメッセージが到達した場合の運用フロー:

1. **検知**: CloudWatchアラーム（#7）がSNSで管理者にメール通知
2. **確認**: AWS CLIまたはコンソールでDLQメッセージの内容を確認
   ```bash
   aws sqs receive-message --queue-url <DLQ_URL> --max-number-of-messages 10
   ```
3. **原因調査**: 対応するLambdaのCloudWatch Logsでエラー原因を特定（`correlation_id` = `event_ts` で検索）
4. **対処**:
   - 一時的な障害の場合: SQS DLQ Redriveでメインキューに再投入
   - コードバグの場合: 修正デプロイ後にRedrive
   - 不正メッセージの場合: DLQからメッセージを削除し、CloudWatch Logsに記録

## Terraformモジュール構成

```
modules/
├── bedrock-agent/        # Agent, Alias
├── bedrock-knowledge-base/ # KB, Data Source, S3 Vectors
├── slack-integration/    # API Gateway, WAF, Lambda (Handler + Processor), SQS
├── notion-sync/          # Lambda (Notion Sync), EventBridge
├── security/             # KMS, IAM Roles/Policies, CloudTrail, Secrets Manager
└── monitoring/           # CloudWatch Dashboards, Alarms, SNS
```
