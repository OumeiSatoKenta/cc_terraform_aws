# 開発ガイドライン (Development Guidelines)

## コーディング規約

### Terraform (HCL)

#### 命名規則

```hcl
# ✅ 良い例: リソース名はsnake_case、説明的な名前
resource "aws_lambda_function" "slack_handler" {
  function_name = "${var.project_name}-slack-handler"
}

resource "aws_s3_bucket" "knowledge_docs" {
  bucket = "${var.project_name}-knowledge-docs-${var.environment}"
}

# ❌ 悪い例: 曖昧な名前、camelCase
resource "aws_lambda_function" "func1" { }
resource "aws_s3_bucket" "myBucket" { }
```

**原則**（[AWS Prescriptive Guidance: Terraform命名規則](https://docs.aws.amazon.com/prescriptive-guidance/latest/terraform-aws-provider-best-practices/structure.html#naming-conventions)に準拠）:

- Terraformリソース名: snake_case、役割を明示
  - モジュール内で唯一のリソースは `main` または `this` と命名
  - リソースタイプをリソース名に繰り返さない（例: ❌ `aws_s3_bucket.s3_bucket` → ✅ `aws_s3_bucket.knowledge_docs`）
  - 単数形を使用（例: ❌ `aws_iam_role.roles` → ✅ `aws_iam_role.lambda_execution`）
- AWS上のリソース名: kebab-case + プロジェクトプレフィックス
  - 例: `${var.project_name}-slack-handler`, `${var.project_name}-knowledge-docs-${var.environment}`
- 変数名: snake_case
  - 数値変数にはユニットを付与（例: `timeout_seconds`, `memory_size_mb`）
  - Boolean変数は肯定的な名前にする（例: `enable_encryption`, `enable_public_access_block`）
- ローカル変数: snake_case
- モジュール名: kebab-case（ディレクトリ名）

#### コードフォーマット

- `terraform fmt` で自動フォーマット（コミット前に必ず実行）
- インデント: 2スペース（HCLデフォルト）

#### ファイル構成

```hcl
# 各モジュールのファイル構成
# main.tf      - リソース定義
# variables.tf - 入力変数（description必須）
# outputs.tf   - 出力値（description必須）

# variables.tf の例
variable "agent_name" {
  description = "Bedrock Agent name"
  type        = string
  default     = "slack-assistant"
}

variable "kms_key_arn" {
  description = "KMS key ARN for encryption"
  type        = string
  # default なし = 必須パラメータ
}
```

#### セキュリティルール

```hcl
# ✅ 必須: S3バケットのパブリックアクセスブロック
resource "aws_s3_bucket_public_access_block" "example" {
  bucket = aws_s3_bucket.example.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# ✅ 必須: KMS暗号化
resource "aws_s3_bucket_server_side_encryption_configuration" "example" {
  bucket = aws_s3_bucket.example.id
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = var.kms_key_arn
    }
    bucket_key_enabled = true
  }
}

# ✅ 必須: IAMロールのCondition制約
data "aws_caller_identity" "current" {}

data "aws_iam_policy_document" "bedrock_trust" {
  statement {
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["bedrock.amazonaws.com"]
    }
    condition {
      test     = "StringEquals"
      variable = "aws:SourceAccount"
      values   = [data.aws_caller_identity.current.account_id]
    }
  }
}
```

### Python (Lambda関数)

#### 命名規則

```python
# ✅ 良い例
def handler(event, context):
    """Lambda entrypoint."""
    pass

def extract_question_text(slack_event: dict) -> str:
    """Slackイベントから質問テキストを抽出する."""
    pass

AGENT_ID = os.environ["BEDROCK_AGENT_ID"]
MAX_RETRY_COUNT = 3

# ❌ 悪い例
def h(e, c): pass
def func1(data): pass
agentId = os.environ["BEDROCK_AGENT_ID"]  # camelCase
```

**原則**:
- 関数: snake_case、動詞で始める
- 変数: snake_case
- 定数: UPPER_SNAKE_CASE
- クラス: PascalCase

#### エラーハンドリング

```python
import json
import logging

logger = logging.getLogger()
logger.setLevel(logging.INFO)


class SlackVerificationError(Exception):
    """Slack署名検証エラー。不正なリクエストを検知した場合に送出する。"""
    pass


def handler(event, context):
    try:
        result = process_message(event)
        return {"statusCode": 200, "body": json.dumps(result)}
    except SlackVerificationError as e:
        logger.warning(f"Slack signature verification failed: {e}")
        return {"statusCode": 401, "body": "Unauthorized"}
    except Exception as e:
        logger.error(f"Unexpected error: {e}", exc_info=True)
        return {"statusCode": 500, "body": "Internal Server Error"}
```

#### シークレット管理

```python
# ✅ 良い例: Secrets Managerから取得
import boto3
import json

def get_secret(secret_arn: str) -> dict:
    client = boto3.client("secretsmanager")
    response = client.get_secret_value(SecretId=secret_arn)
    return json.loads(response["SecretString"])

# Lambda環境変数にはARNのみ設定
SLACK_SECRET_ARN = os.environ["SLACK_SECRET_ARN"]
slack_creds = get_secret(SLACK_SECRET_ARN)

# ❌ 悪い例: 環境変数に直接トークンを設定
SLACK_BOT_TOKEN = os.environ["SLACK_BOT_TOKEN"]  # 絶対にやらない
```

#### Secrets Manager シークレット構造

Slack Bot Token（シークレット名: `${project_name}-slack`）:
```json
{
  "bot_token": "xoxb-XXXXXXXXX-XXXXXXXXX-XXXXXXXXXXXXXXXXXXXXXXXX",
  "signing_secret": "XXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXX"
}
```

Notion API Token（シークレット名: `${project_name}-notion`）:
```json
{
  "token": "secret_XXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXX"
}
```

## Terraformバックエンド設定

### backend.tf

Terraform StateをS3リモートバックエンドで管理する。

```hcl
# backend.tf
# 注: backend ブロック内では変数（var.*）やローカル値（local.*）は使用不可。
#      Terraform仕様により、backend設定はリテラル値のみ許容される。
terraform {
  backend "s3" {
    bucket  = "bedrock-slack-assistant-terraform-state"
    key     = "terraform.tfstate"
    region  = "us-east-1"
    encrypt = true
  }
}
```

### バックエンド初期化手順

```bash
# 1. S3バケットの作成（初回のみ）
aws s3 mb s3://bedrock-slack-assistant-terraform-state --region us-east-1

# 2. S3バケットのバージョニング有効化（State復元用）
aws s3api put-bucket-versioning \
  --bucket bedrock-slack-assistant-terraform-state \
  --versioning-configuration Status=Enabled

# 3. S3バケットの暗号化設定
aws s3api put-bucket-encryption \
  --bucket bedrock-slack-assistant-terraform-state \
  --server-side-encryption-configuration '{
    "Rules": [{"ApplyServerSideEncryptionByDefault": {"SSEAlgorithm": "AES256"}}]
  }'

# 4. S3バケットのパブリックアクセスブロック
aws s3api put-public-access-block \
  --bucket bedrock-slack-assistant-terraform-state \
  --public-access-block-configuration \
    BlockPublicAcls=true,IgnorePublicAcls=true,BlockPublicPolicy=true,RestrictPublicBuckets=true

# 5. Terraform初期化
terraform init
```

## Secrets Manager シークレットの初期作成

Terraformで `aws_secretsmanager_secret` リソースを管理するが、シークレット**値**（トークン等）は手動で初期設定する。

```bash
# 1. Slack Bot Token / Signing Secret の登録
aws secretsmanager create-secret \
  --name "bedrock-slack-assistant-slack" \
  --region us-east-1 \
  --secret-string '{"bot_token":"xoxb-YOUR-TOKEN","signing_secret":"YOUR-SIGNING-SECRET"}'

# 2. Notion API Token の登録
aws secretsmanager create-secret \
  --name "bedrock-slack-assistant-notion" \
  --region us-east-1 \
  --secret-string '{"token":"secret_YOUR-NOTION-TOKEN"}'
```

> **注**: Terraformは `aws_secretsmanager_secret`（シークレットの定義）のみ管理し、`aws_secretsmanager_secret_version`（シークレット値）は管理しない。トークンの更新はAWSコンソールまたはCLIで実施する。

## Lambdaデプロイパッケージのビルド手順

### ビルド方法

Lambda関数はPython依存ライブラリを含めたZIPパッケージとしてデプロイする。

```bash
# 関数ごとのビルドスクリプト例（slack_handler）
cd lambda/slack_handler
pip install -r requirements.txt -t package/
cp index.py package/
cd package && zip -r ../../build/slack_handler.zip . && cd ../..

# message_processor
cd lambda/message_processor
pip install -r requirements.txt -t package/
cp index.py package/
cd package && zip -r ../../build/message_processor.zip . && cd ../..

# notion_sync
cd lambda/notion_sync
pip install -r requirements.txt -t package/
cp index.py package/
cd package && zip -r ../../build/notion_sync.zip . && cd ../..
```

### Lambda Layers（共通依存ライブラリ）

複数Lambda関数で共有する依存ライブラリはLambda Layerとして分離する。

```bash
# 共通レイヤーのビルド
cd lambda/layers/common
pip install -r requirements.txt -t python/
zip -r ../../build/common_layer.zip python/
```

### Terraformでのビルド済みパッケージ参照

```hcl
# data "archive_file" は source_dir のみをZIP化する。
# pip install済みのpackage/ディレクトリを source_dir に指定する。
data "archive_file" "slack_handler" {
  type        = "zip"
  source_dir  = "${path.module}/lambda/slack_handler/package"
  output_path = "${path.module}/build/slack_handler.zip"
}
```

> **注**: 開発時は上記のビルドスクリプトを手動実行する。CI/CD導入後はGitHub Actionsで自動化する。

## 環境変数ファイル管理

### terraform.tfvarsの運用

- `terraform.tfvars` は `.gitignore` で除外し、Gitコミットしない
- `terraform.tfvars.example` にサンプル値を記載し、コミットする
- 機密情報（APIトークン等）は含めず、Secrets Managerで管理する
- チームメンバーは `terraform.tfvars.example` をコピーして `terraform.tfvars` を作成する

```hcl
# terraform.tfvars.example
region       = "us-east-1"
project_name = "bedrock-slack-assistant"
environment  = "dev"

# Secrets ManagerのARN（実際の値はSecrets Managerで管理）
slack_secret_arn  = "arn:aws:secretsmanager:us-east-1:ACCOUNT_ID:secret:slack-bot-token"
notion_secret_arn = "arn:aws:secretsmanager:us-east-1:ACCOUNT_ID:secret:notion-api-token"
```

### .gitignore 設定

```gitignore
# Terraform
*.tfstate
*.tfstate.*
.terraform/
terraform.tfvars
*.auto.tfvars

# 以下はコミット対象
# terraform.tfvars.example
```

## Git運用ルール

### ブランチ戦略

```
main
  └─ develop
      ├─ feature/bedrock-agent-setup
      ├─ feature/slack-integration
      ├─ feature/notion-sync
      ├─ fix/lambda-timeout
      └─ docs/update-architecture
```

**ブランチ種別**:
- `main`: terraform applyできる安定状態
- `develop`: 開発統合ブランチ
- `feature/{module-name}`: モジュール単位の機能開発
- `fix/{description}`: バグ修正
- `docs/{description}`: ドキュメント更新

### コミットメッセージ規約

```
<type>(<scope>): <subject>

<body>
```

**Type**:
- `feat`: 新リソース・機能追加
- `fix`: バグ修正
- `docs`: ドキュメント更新
- `refactor`: リファクタリング
- `test`: テスト追加・修正
- `chore`: ビルド・CI設定等

**Scope**: モジュール名またはコンポーネント名

**例**:
```
feat(bedrock-agent): Bedrock Agentリソースの初期構成を追加

- aws_bedrockagent_agent リソース定義
- IAMロール・ポリシー設定
- KMS暗号化設定
- Agent Alias定義
```

### プルリクエストプロセス

**作成前のチェック**:
- [ ] `terraform fmt` でフォーマット済み
- [ ] `terraform validate` がパス
- [ ] `checkov -d . --framework terraform --quiet --compact` がパス（必須）
- [ ] `terraform plan` で意図しない変更がないこと
- [ ] シークレットがコードに含まれていないこと
- [ ] 変数にdescriptionが設定されていること

**terraform plan結果の添付**:
- 現在: PRに手動でterraform plan結果を貼り付け
- 将来: GitHub Actionsで自動実行・PR自動コメントを導入予定（CI/CDパイプライン構築後）

**PRテンプレート**:
```markdown
## 概要
[変更内容の簡潔な説明]

## 変更されるAWSリソース
- [リソース1]: [作成/更新/削除]
- [リソース2]: [作成/更新/削除]

## terraform plan 結果
```
Plan: X to add, Y to change, Z to destroy.
```

## セキュリティチェック
- [ ] S3バケットにパブリックアクセスブロック設定済み
- [ ] KMS暗号化が有効
- [ ] IAMポリシーが最小権限
- [ ] シークレットがSecrets Managerで管理されている

## テスト
- [ ] terraform validate パス
- [ ] terraform plan 確認済み
```

## テスト戦略

### Terraform テスト

```bash
# バリデーション
terraform validate

# フォーマットチェック
terraform fmt -check -recursive

# プランの確認
terraform plan -var-file=terraform.tfvars

# Checkov セキュリティスキャン（必須: PRマージ前に実行すること）
checkov -d . --framework terraform --quiet --compact
```

### Lambda ユニットテスト

```bash
# テスト実行
cd tests/
pip install -r requirements-test.txt
pytest unit/ -v --cov=lambda

# カバレッジレポート
pytest unit/ --cov=lambda --cov-report=html
```

### テスト命名規則

```python
# パターン: test_{対象}_{条件}_{期待結果}
def test_slack_handler_valid_signature_returns_200():
    pass

def test_slack_handler_invalid_signature_returns_401():
    pass

def test_message_processor_kb_hit_returns_answer_with_source():
    pass

def test_message_processor_kb_miss_returns_error_message():
    pass
```

### テスト用conftest.py

```python
# tests/conftest.py
import sys
from pathlib import Path

# "lambda" はPython予約語のため通常のimportが不可。
# 各Lambda関数のpackage/ディレクトリをsys.pathに追加して直接importを可能にする。
LAMBDA_DIR = Path(__file__).parent.parent / "lambda"
for func_dir in ["slack_handler", "message_processor", "notion_sync"]:
    sys.path.insert(0, str(LAMBDA_DIR / func_dir))
```

### 最小限テストコード例

```python
# tests/unit/test_slack_handler.py
import json
import os

import pytest
from moto import mock_aws


@pytest.fixture(autouse=True)
def env_vars():
    """テスト用環境変数を設定する。"""
    os.environ["QUEUE_URL"] = "https://sqs.us-east-1.amazonaws.com/123456789012/test-queue"
    os.environ["SLACK_SECRET_ARN"] = "arn:aws:secretsmanager:us-east-1:123456789012:secret:test-slack"
    os.environ["IDEMPOTENCY_TABLE_NAME"] = "test-idempotency"
    yield
    for key in ["QUEUE_URL", "SLACK_SECRET_ARN", "IDEMPOTENCY_TABLE_NAME"]:
        os.environ.pop(key, None)


@mock_aws
def test_slack_handler_url_verification_returns_challenge():
    """URL Verification Challengeに正しく応答すること。"""
    # 注: "lambda" はPython予約語のため直接importできない。
    # conftest.py で sys.path に lambda/slack_handler/ を追加する方式を推奨。
    import importlib
    index = importlib.import_module("index")  # sys.path設定前提
    handler = index.handler

    event = {
        "headers": {"x-slack-request-timestamp": "1234567890", "x-slack-signature": "v0=valid"},
        "body": json.dumps({"type": "url_verification", "challenge": "test-challenge"}),
    }
    # Note: 実際のテストではSlack署名検証をモックする必要あり
    # response = handler(event, None)
    # assert response["statusCode"] == 200
    pass
```

## 開発環境セットアップ

### 必要なツール

| ツール | バージョン | インストール方法 |
|--------|-----------|-----------------|
| Terraform | >= 1.9 | `brew install terraform` |
| Python | 3.12 | `brew install python@3.12` |
| AWS CLI | v2 | `brew install awscli` |
| pytest | >= 8.0 | `pip install pytest` |
| checkov | latest | `pip install checkov` |

### セットアップ手順

```bash
# 1. リポジトリのクローン
git clone <repository-url>
cd terraform_aws

# 2. AWS認証設定
aws configure --profile bedrock-project
export AWS_PROFILE=bedrock-project

# 3. Terraform初期化
cp terraform.tfvars.example terraform.tfvars
# terraform.tfvarsを編集（リージョン、プロジェクト名等）
# 初回のみ: S3バックエンドの初期化（「Terraformバックエンド設定」セクション参照）
terraform init

# 4. バリデーション
terraform validate
terraform fmt -check -recursive

# 5. Python仮想環境セットアップ（Lambda開発用）
python3.12 -m venv .venv
source .venv/bin/activate
pip install -r tests/requirements-test.txt

# 6. テスト実行
pytest tests/unit/ -v
```

## コードレビュー基準

### Terraform レビューポイント

**セキュリティ**:
- [ ] S3バケットにpublic access block設定があるか
- [ ] KMS暗号化が全リソースに適用されているか
- [ ] IAMポリシーが最小権限か（`*`リソースは原則禁止）
- [ ] Secrets Managerでシークレットが管理されているか
- [ ] CloudTrailが有効か

**品質**:
- [ ] 全変数にdescription・typeが設定されているか
- [ ] リソース名が命名規則に従っているか
- [ ] タグが統一的に付与されているか（`default_tags`使用推奨）
- [ ] ハードコードされた値がないか（変数化されているか）

### Lambda レビューポイント

**セキュリティ**:
- [ ] シークレットがSecrets Managerから取得されているか
- [ ] 入力バリデーションが適切か
- [ ] エラーメッセージに機密情報が含まれていないか

**品質**:
- [ ] エラーハンドリングが適切か
- [ ] ロギングが十分か
- [ ] タイムアウト設定が適切か

### PRマージ承認フロー（将来定義予定）

> **TODO**: チーム体制確定後に以下を定義する
> - 必要承認者数（例: 1名 or 2名）
> - レビュアー選定基準（例: CODEOWNERS、モジュール担当者）
> - マージ権限（例: 承認後のみマージ可、Adminのみ等）
> - ブランチ保護ルール（例: main直接pushの禁止、CI必須パス）
