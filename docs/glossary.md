# プロジェクト用語集 (Glossary)

## 概要

このドキュメントは、Bedrock Slack AI Assistantプロジェクトで使用される用語の定義を管理します。

**更新日**: 2026-02-11

## ドメイン用語

### ナレッジベース (Knowledge Base)

**定義**: 社内ドキュメント（Notion、S3）をベクトル化して格納し、自然言語による検索を可能にするデータストア

**説明**: Amazon Bedrock Knowledge Baseとして構築される。ドキュメントはチャンキング（分割）され、Embeddingモデルでベクトル化された後、S3 Vectorsに格納される。質問に対してベクトル類似検索を行い、関連するコンテキストをFoundation Modelに提供する。

**関連用語**: RAG, S3 Vectors, データソース, チャンキング

**英語表記**: Knowledge Base

### RAG (Retrieval Augmented Generation)

**定義**: 外部知識ベースから関連情報を検索（Retrieval）し、その情報を基にAIが回答を生成（Generation）する手法

**説明**: ナレッジベースからベクトル類似検索で関連ドキュメントを取得し、そのコンテキストをFoundation Modelに付与して回答を生成する。これにより、モデルの学習データに含まれない社内固有の情報にも回答可能になる。

**関連用語**: ナレッジベース, ベクトル検索, Foundation Model

**英語表記**: Retrieval Augmented Generation

### データソース (Data Source)

**定義**: ナレッジベースに取り込むドキュメントの格納元

**説明**: 本プロジェクトではS3バケットをデータソースとして使用する。S3には直接アップロードされたドキュメントと、Notion API経由で同期されたMarkdownファイルが格納される。

**関連用語**: ナレッジベース, Notion同期, S3

**使用例**:
- S3データソース: PDF、Markdown、テキストファイル
- Notion同期データ: Notion API（notion-client SDK）経由で変換されたMarkdownファイル

**英語表記**: Data Source

### Notion同期 (Notion Sync)

**定義**: Notion上の社内Wikiデータを、Notion公式API（notion-client SDK）経由でS3に定期的にエクスポート同期する処理

**説明**: Lambda関数がNotion公式API（notion-client SDK）を使用してNotionのページ・データベースを取得し、Markdown形式に変換してS3にアップロードする。EventBridge Schedulerで6時間ごとに自動実行される。

**関連用語**: データソース, EventBridge, notion-client SDK

**英語表記**: Notion Synchronization

## 技術用語

### Amazon Bedrock Agent

**定義**: Foundation Modelを活用し、ナレッジベース検索やアクション実行を自動的にオーケストレーションするAWSマネージドサービス

**公式サイト**: https://docs.aws.amazon.com/bedrock/latest/userguide/agents.html

**本プロジェクトでの用途**: Slack質問に対する回答生成の中核。RAG検索による社内ナレッジからの回答生成を自動的にオーケストレーションする。

**Terraformリソース**: `aws_bedrockagent_agent`, `aws_bedrockagent_agent_alias`

### Amazon S3 Vectors

**定義**: Amazon S3上に構築されたサーバーレスのベクトルデータベースサービス

**公式サイト**: https://docs.aws.amazon.com/AmazonS3/latest/userguide/s3-vectors.html

**本プロジェクトでの用途**: ナレッジベースのベクトルストアとして使用。ドキュメントのEmbeddingベクトルを格納し、cosine類似検索を提供する。

**Terraformリソース**: `aws_s3vectors_vector_bucket`, `aws_s3vectors_index`

**メタデータ設定**: Bedrock KB と連携する場合、インデックス作成時に `AMAZON_BEDROCK_TEXT`（テキストチャンク）と `AMAZON_BEDROCK_METADATA`（ソース帰属メタデータ）を non-filterable metadata keys として設定する必要がある。デフォルトでは全メタデータが filterable（上限2048バイト）のため、テキストチャンクが上限を超えてインジェスションが失敗する。

### Foundation Model (FM)

**定義**: 大規模データで事前学習された汎用AIモデル。タスクに応じてプロンプトで指示して使用する

**本プロジェクトでの用途**: Anthropic Claude 4.5 Sonnet をBedrock Agentのオーケストレーション・回答生成に使用

**モデルID**: `anthropic.claude-sonnet-4-5-20250929-v1:0`（[Bedrock正式モデルID](https://docs.aws.amazon.com/bedrock/latest/userguide/knowledge-base-supported.html)）。Bedrock Agentで使用する場合はオンデマンドスループットが非対応のため、推論プロファイルID `us.anthropic.claude-sonnet-4-5-20250929-v1:0` を指定する必要がある（us-east-1リージョンで利用可能を確認済み: 2026-02-12）

### Embedding Model

**定義**: テキストを固定次元のベクトル（数値配列）に変換するモデル

**本プロジェクトでの用途**: Amazon Titan Embed Text v2 を使用してドキュメントと質問をベクトル化し、類似検索を可能にする

**モデルID**: `amazon.titan-embed-text-v2:0`

**次元数**: 512（256/512/1024から選択可能、本プロジェクトではコストと精度のバランスで512を採用）

### Slack Bolt

**定義**: Slack公式のアプリ開発SDK（Python/JavaScript/Java対応）

**公式サイト**: https://slack.dev/bolt-python/

**本プロジェクトでの用途**: Lambda上でSlack Events APIの受信・署名検証・メッセージ返信を処理

**バージョン**: >= 1.20

### notion-client SDK

**定義**: Notion公式APIのPython SDKライブラリ

**公式サイト**: https://github.com/ramnes/notion-sdk-py

**本プロジェクトでの用途**: Notion Sync Lambda関数からNotion APIを呼び出し、ページ・データベースを取得してS3に同期する

**バージョン**: >= 2.0

## 略語・頭字語

### RAG

**正式名称**: Retrieval Augmented Generation

**意味**: 検索拡張生成。外部知識ベースから情報を検索し、AIの回答を補強する手法

**本プロジェクトでの使用**: Bedrock Knowledge Baseを使用したドキュメント検索 + Claude 4.5による回答生成

### IaC

**正式名称**: Infrastructure as Code

**意味**: インフラストラクチャをコードで定義・管理する手法

**本プロジェクトでの使用**: Terraformによる全AWSリソースの宣言的管理

### KMS

**正式名称**: AWS Key Management Service

**意味**: 暗号鍵の作成・管理サービス

**本プロジェクトでの使用**: S3, S3 Vectors, Secrets Manager, SQS, Bedrock Agentの暗号化

### DLQ

**正式名称**: Dead Letter Queue

**意味**: 処理に失敗したメッセージを退避するキュー

**本プロジェクトでの使用**: SQSメッセージ処理が3回失敗した場合にDLQへ移動

### WAF

**正式名称**: Web Application Firewall

**意味**: WebアプリケーションをHTTPレベルの攻撃から保護するファイアウォール

**本プロジェクトでの使用**: API Gatewayに適用し、レートリミット・マネージドルールで保護

### FM

**正式名称**: Foundation Model

**意味**: 大規模事前学習済みAIモデル

**本プロジェクトでの使用**: Claude Sonnet 4.5 `us.anthropic.claude-sonnet-4-5-20250929-v1:0` (回答生成、推論プロファイル経由), Titan Embed Text v2 `amazon.titan-embed-text-v2:0` (ベクトル化)（us-east-1リージョンで利用可能を確認済み: 2026-02-12）

## Terraform / IaC用語

### Terraform

**定義**: HashiCorpが開発した、インフラストラクチャをコード（HCL）で宣言的に定義・管理するIaCツール

**公式サイト**: https://www.terraform.io/

**本プロジェクトでの用途**: 全AWSリソースのプロビジョニング・管理。モジュール分割により再利用性を確保

**バージョン**: >= 1.9

### HCL (HashiCorp Configuration Language)

**定義**: Terraformの設定ファイルで使用される宣言的な設定言語

**本プロジェクトでの用途**: `.tf` ファイルの記述言語。リソース定義、変数、出力値の宣言に使用

### Terraformモジュール (Terraform Module)

**定義**: 関連するTerraformリソースをグループ化し、再利用可能な単位としてパッケージ化したもの

**本プロジェクトでの用途**: `modules/` 配下に6モジュール（security, bedrock-knowledge-base, bedrock-agent, slack-integration, notion-sync, monitoring）を配置

### Terraform State

**定義**: Terraformが管理するリソースの現在の状態を記録するファイル（`terraform.tfstate`）

**本プロジェクトでの用途**: リモートバックエンド（S3）で状態管理。バージョニング有効化によりState復元が可能

### Checkov

**定義**: Terraformコードの静的セキュリティ解析ツール。CIS Benchmarks等のポリシーに基づき脆弱性を検出

**公式サイト**: https://www.checkov.io/

**本プロジェクトでの用途**: PRマージ前の必須セキュリティスキャン

## アーキテクチャ用語

### サーバーレスアーキテクチャ (Serverless Architecture)

**定義**: サーバーの管理・プロビジョニングが不要な、イベント駆動型のクラウドアーキテクチャ

**本プロジェクトでの適用**: 全コンピュートリソースをLambdaで実行。EC2/ECS/Fargateは不使用。API Gateway, SQS, S3, S3 Vectors等の全マネージドサービスで構成。

**メリット**: 運用負荷ゼロ、従量課金、自動スケーリング

### 非同期デカップリング (Asynchronous Decoupling)

**定義**: SQSキューを介してリクエスト受信と処理実行を分離するパターン

**本プロジェクトでの適用**: Slack Events APIの3秒ack要件に対応するため、Slack Handler LambdaがSQSにメッセージを送信して即座にack、Message Processor LambdaがSQSからメッセージを取得してBedrock Agent処理を実行。

**図解**:
```
Slack → API GW → Lambda(ack) → SQS → Lambda(処理) → Bedrock Agent
                   ↓ 200 OK                              ↓
                  (3秒以内)                        Slack(返信)
```

### 最小権限の原則 (Principle of Least Privilege)

**定義**: 各コンポーネントに対して、その機能を遂行するために必要な最小限の権限のみを付与する原則

**本プロジェクトでの適用**: 各Lambda関数に専用のIAMロールを割り当て、必要なサービス・リソースへのアクセスのみ許可。`sts:AssumeRole`にSourceAccount条件を付与。

## ステータス・状態

### Bedrock Agent セッション状態

| ステータス | 意味 | 遷移条件 | 次の状態 |
|----------|------|---------|---------|
| ACTIVE | セッション進行中 | 質問受信 | ACTIVE / EXPIRED |
| EXPIRED | セッション期限切れ | idle_session_ttl超過 | (終了) |

### SQS メッセージ状態

| ステータス | 意味 | 遷移条件 | 次の状態 |
|----------|------|---------|---------|
| QUEUED | キュー内待機中 | Lambda Event Source Mappingがポーリング | PROCESSING |
| PROCESSING | Lambda処理中（Visibility Timeout内） | メッセージ受信 | COMPLETED / RETRY |
| RETRY | リトライ待ち（Visibility Timeout後に再表示） | 処理失敗またはLambdaタイムアウト | PROCESSING / DLQ |
| DLQ | 最終失敗（Dead Letter Queue） | maxReceiveCount（3回）超過 | (要手動確認) |
| COMPLETED | 処理完了（自動削除） | Lambda正常終了時に自動削除 | - |

> **注**: Lambda SQS Event Source Mappingでは、Lambda関数が正常終了すると、メッセージはキューから**自動的に削除**される（[AWS公式ドキュメント](https://docs.aws.amazon.com/lambda/latest/dg/services-sqs-configure.html)）。失敗時はVisibility Timeout後にキューに戻り、`maxReceiveCount`を超えるとDLQに移動する。

```mermaid
stateDiagram-v2
    [*] --> QUEUED
    QUEUED --> PROCESSING: Lambda Event Source Mapping
    PROCESSING --> COMPLETED: Lambda正常終了
    PROCESSING --> RETRY: 処理失敗 / タイムアウト
    RETRY --> PROCESSING: Visibility Timeout後リトライ
    RETRY --> DLQ: maxReceiveCount超過
    COMPLETED --> [*]: 自動削除
    DLQ --> [*]: 要手動確認
```
