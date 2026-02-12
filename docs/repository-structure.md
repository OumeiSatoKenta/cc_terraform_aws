# リポジトリ構造定義書 (Repository Structure Document)

## プロジェクト構造

> **注**: 本構造は実装目標（Target State）です。
> - **Current State**: `docs/`、設定ファイル（`.claude/`, `.serena/`, `.mcp.json`, `CLAUDE.md`）、`prompt.md` のみ存在
> - **Target State**: 以下のツリーに示す全ファイルが実装フェーズで作成される
> - `build/` ディレクトリ: Lambda ZIPアーカイブの出力先（`.gitignore` で除外）

```
terraform_aws/
├── main.tf                        # ルートモジュール（モジュール呼び出し）
├── variables.tf                   # 入力変数定義
├── outputs.tf                     # 出力値定義
├── terraform.tfvars.example       # 変数値のサンプル
├── providers.tf                   # プロバイダー設定
├── versions.tf                    # Terraform・プロバイダーバージョン制約
├── locals.tf                      # ローカル変数・共通タグ
├── backend.tf                     # Terraformバックエンド設定（S3リモートState）
│
├── modules/                       # Terraformモジュール
│   ├── bedrock-agent/             # Bedrock Agent関連リソース
│   │   ├── main.tf
│   │   ├── variables.tf
│   │   ├── outputs.tf
│   │   └── instruction.txt        # Agent Instruction（日本語、file()で読み込み）
│   ├── bedrock-knowledge-base/    # Knowledge Base + S3 Vectors
│   │   ├── main.tf
│   │   ├── variables.tf
│   │   └── outputs.tf
│   ├── slack-integration/         # Slack連携（API GW, Lambda, SQS, WAF）
│   │   ├── main.tf
│   │   ├── variables.tf
│   │   └── outputs.tf
│   ├── notion-sync/               # Notion API同期
│   │   ├── main.tf
│   │   ├── variables.tf
│   │   └── outputs.tf
│   ├── security/                  # KMS, IAM, CloudTrail
│   │   ├── main.tf
│   │   ├── variables.tf
│   │   └── outputs.tf
│   └── monitoring/                # CloudWatch Dashboard, Alarms, メトリクスフィルター
│       ├── main.tf
│       ├── variables.tf
│       └── outputs.tf
│
├── lambda/                        # Lambda関数ソースコード（※実装時に作成）
│   ├── slack_handler/             # Slack Events Handler
│   │   ├── index.py
│   │   └── requirements.txt
│   ├── message_processor/         # Bedrock Agent呼び出し + Slack返信
│   │   ├── index.py
│   │   └── requirements.txt
│   ├── notion_sync/               # Notion API → S3同期
│   │   ├── index.py
│   │   └── requirements.txt
│   └── layers/                    # Lambda Layers
│       └── common/                # 共通依存ライブラリ
│           └── requirements.txt
│
├── build/                         # Lambda ZIPアーカイブ出力先（.gitignore対象）
│
├── docs/                          # プロジェクトドキュメント
│   ├── ideas/                     # 初期要件・アイデア
│   │   └── initial-requirements.md
│   ├── product-requirements.md    # プロダクト要求定義書
│   ├── functional-design.md       # 機能設計書
│   ├── architecture.md            # アーキテクチャ設計書
│   ├── repository-structure.md    # リポジトリ構造定義書（本ドキュメント）
│   ├── development-guidelines.md  # 開発ガイドライン
│   ├── glossary.md                # 用語集
│   └── cost-estimate.md           # コスト試算書
│
├── tests/                         # テストコード（※実装時に作成）
│   ├── requirements-test.txt      # テスト用依存ライブラリ（pytest, moto等）
│   ├── unit/                      # ユニットテスト
│   │   ├── test_slack_handler.py
│   │   ├── test_message_processor.py
│   │   └── test_notion_sync.py
│   └── integration/               # 統合テスト
│       └── test_message_flow.py
│
├── .claude/                       # Claude Code設定
│   ├── commands/                  # スラッシュコマンド
│   ├── skills/                    # スキル定義
│   └── agents/                    # エージェント定義
│
├── .serena/                       # Serena MCP設定
├── .mcp.json                      # MCP Server設定
├── CLAUDE.md                      # Claude Code指示
└── .gitignore                     # Git除外設定
```

## ディレクトリ詳細

### modules/ (Terraformモジュール)

#### bedrock-agent/

**役割**: Bedrock Agent、Agent Aliasの定義

**配置ファイル**:
- `main.tf`: `aws_bedrockagent_agent`, `aws_bedrockagent_agent_alias`, `aws_bedrockagent_agent_knowledge_base_association`
- `variables.tf`: agent_name, foundation_model_id, kms_key_arn等
- `outputs.tf`: agent_id, agent_alias_id, agent_arn
- `instruction.txt`: Agent Instruction（日本語テキスト、`file()` 関数で読み込み）

**依存関係**:
- 依存: security (KMS key, IAM roles), bedrock-knowledge-base (KB ID)

#### bedrock-knowledge-base/

**役割**: Knowledge Base、S3 Vectorsベクトルストア、S3データソースの定義

**配置ファイル**:
- `main.tf`: `aws_s3vectors_vector_bucket`, `aws_s3vectors_index`, `aws_bedrockagent_knowledge_base`, `aws_bedrockagent_data_source`, `aws_s3_bucket` (docs)
- `variables.tf`: kb_name, embedding_model_arn, vector_dimension, s3_bucket_name等
- `outputs.tf`: knowledge_base_id, vector_bucket_arn, docs_bucket_arn

**依存関係**:
- 依存: security (KMS key, IAM roles)

#### slack-integration/

**役割**: Slack Events API受信に必要な全リソース

**配置ファイル**:
- `main.tf`: `aws_apigatewayv2_api`, `aws_wafv2_web_acl`, `aws_lambda_function` x2, `aws_sqs_queue` x2 (main + DLQ), `aws_dynamodb_table` (Idempotency Store)
- `variables.tf`: slack_secret_arn, agent_id, agent_alias_id等
- `outputs.tf`: api_endpoint, slack_handler_arn

**依存関係**:
- 依存: security (KMS key, IAM roles, Secrets), bedrock-agent (agent_id, alias_id)

#### notion-sync/

**役割**: Notion API → S3定期同期

**配置ファイル**:
- `main.tf`: `aws_lambda_function`, `aws_scheduler_schedule`
- `variables.tf`: notion_secret_arn, docs_bucket, kb_id, datasource_id等
- `outputs.tf`: lambda_arn, schedule_arn

**依存関係**:
- 依存: security (KMS key, IAM roles, Secrets), bedrock-knowledge-base (KB ID, data source ID, S3 bucket)

#### monitoring/

**役割**: CloudWatch Dashboard、アラーム、メトリクスフィルターの定義

**配置ファイル**:
- `main.tf`: `aws_cloudwatch_dashboard`, `aws_cloudwatch_metric_alarm` x複数, `aws_cloudwatch_log_metric_filter` x複数
- `variables.tf`: alarm_email, lambda_function_names, agent_id, error_threshold等
- `outputs.tf`: dashboard_url, alarm_arns

**監視対象**:
- Lambda: エラー率、Duration、Throttles、同時実行数
- SQS: ApproximateAgeOfOldestMessage、DLQメッセージ数
- API Gateway: 5xx、Latency（HTTP APIメトリクス名。REST APIの場合は5XXError）
- Bedrock Agent: InvocationErrors、Latency

**依存関係**:
- 依存: security (IAM roles), slack-integration (Lambda ARN, SQS ARN), bedrock-agent (Agent ID)

#### security/

**役割**: 横断的セキュリティリソース（KMS、IAM、CloudTrail）

**配置ファイル**:
- `main.tf`: `aws_kms_key`, `aws_iam_role` x複数, `aws_iam_role_policy` x複数, `aws_cloudtrail`, `aws_secretsmanager_secret` x2 (Slack, Notion)
- `variables.tf`: account_id, region等
- `outputs.tf`: kms_key_arn, role_arns

**依存関係**:
- 依存なし（他の全モジュールから依存される基盤モジュール）

### lambda/ (Lambda関数ソースコード)

#### 命名規則
- ディレクトリ名: snake_case
- Pythonファイル: snake_case
- エントリーポイント: `index.py` の `handler` 関数

#### 各Lambda関数の構成
```
lambda/{function_name}/
├── index.py              # エントリーポイント（handler関数）
└── requirements.txt      # Python依存ライブラリ
```

### tests/ (テストコード)

#### unit/
- パターン: `test_{lambda_function_name}.py`
- フレームワーク: pytest + moto (AWSモック)

#### integration/
- パターン: `test_{scenario}.py`
- フレームワーク: pytest + LocalStack

> **注**: テストファイルの具体的な構成・テストケースは、各Lambda関数の実装時に確定する。上記は命名規則とディレクトリ構造の方針を示す。

## ファイル配置規則

### Terraformファイル

| ファイル種別 | 配置先 | 命名規則 | 例 |
|------------|--------|---------|-----|
| ルート設定 | プロジェクトルート | 固定名 | main.tf, variables.tf, backend.tf |
| モジュール | modules/{module-name}/ | kebab-case | bedrock-agent/ |
| モジュールファイル | modules/{name}/ | main.tf, variables.tf, outputs.tf | - |

### Lambda関数ファイル

| ファイル種別 | 配置先 | 命名規則 | 例 |
|------------|--------|---------|-----|
| 関数コード | lambda/{function_name}/ | snake_case | slack_handler/ |
| エントリーポイント | lambda/{name}/index.py | 固定名 | index.py |
| 依存定義 | lambda/{name}/requirements.txt | 固定名 | requirements.txt |
| 共通レイヤー | lambda/layers/{name}/ | snake_case | common/ |

### テストファイル

| テスト種別 | 配置先 | 命名規則 | 例 |
|-----------|--------|---------|-----|
| ユニットテスト | tests/unit/ | test_{対象}.py | test_slack_handler.py |
| 統合テスト | tests/integration/ | test_{シナリオ}.py | test_message_flow.py |

## 命名規則

### Terraformリソース名（[AWS Prescriptive Guidance](https://docs.aws.amazon.com/prescriptive-guidance/latest/terraform-aws-provider-best-practices/structure.html#naming-conventions)準拠）
- snake_case、役割を明示
- モジュール内で唯一のリソースは `main` または `this` と命名
- リソースタイプをリソース名に繰り返さない
- 単数形を使用
- 例: `aws_bedrockagent_agent.slack_assistant`, `aws_lambda_function.slack_handler`, `aws_kms_key.main`

### AWS リソース名（実際のAWS上の名前）
- kebab-case + プロジェクトプレフィックス + 環境サフィックス
- 例: `bedrock-slack-assistant-agent-dev`, `bedrock-slack-assistant-kb-dev`, `bedrock-slack-assistant-knowledge-docs-dev`

### 変数名
- Terraform変数: snake_case
- 数値変数にはユニットを付与（例: `timeout_seconds`, `memory_size_mb`）
- Boolean変数は肯定的な名前（例: `enable_encryption`）
- 例: `agent_name`, `foundation_model_id`, `kms_key_arn`

## 依存関係のルール

### モジュール間の依存

```mermaid
graph TD
    security["security<br/>(基盤モジュール)"]
    kb["bedrock-knowledge-base"]
    agent["bedrock-agent"]
    slack["slack-integration"]
    notion["notion-sync"]
    monitoring["monitoring"]

    security --> kb
    security --> agent
    security --> slack
    security --> notion
    security --> monitoring
    kb --> agent
    kb --> notion
    agent --> slack
    slack --> monitoring
    agent --> monitoring
```

> **凡例**: 矢印 `A --> B` は「モジュールAがモジュールBに出力値を提供する（BがAに依存する）」ことを意味する。例: `security --> kb` は、securityモジュールのKMS鍵ARN等をbedrock-knowledge-baseモジュールが変数として受け取ることを示す。

**禁止される依存**:
- 他のモジュール → security への逆方向依存（securityが他モジュールの出力値を参照すること。循環依存防止）
- slack-integration → notion-sync (直接の依存なし)

## 除外設定

### .gitignore

```
# Terraform
.terraform/
*.tfstate
*.tfstate.backup
*.tfplan
terraform.tfvars

# Lambda build artifacts
build/
lambda/**/package/
lambda/**/*.zip

# Python
__pycache__/
*.pyc
.venv/

# IDE
.idea/
.vscode/
*.swp

# OS
.DS_Store

# Secrets
.env
*.pem

# Steering files
.steering/

# Test
.coverage
htmlcov/
```
