# 初期要求仕様: Bedrock Agent RAG + Slack連携基盤

## プロダクトの基本的なアイデア

Amazon Bedrock Agentを中核とした、社内ナレッジ検索AIアシスタント基盤をTerraformで構築する。
**完全サーバーレスアーキテクチャ**で構成し、EC2やECSなどの常時稼働リソースは使用しない。
Slackから自然言語で質問すると、社内ナレッジ（Notion、S3）をRAGで検索して回答を生成する。
Foundation ModelにはAnthropic Claude 4.5 Sonnet/Haikuを使用する。

## 解決したい課題

1. **社内ナレッジの分散**: Notion、S3、各種ドキュメントに情報が散在し、必要な情報を見つけるのに時間がかかる
2. **検索の非効率性**: キーワード検索では意図した情報にたどり着けないことが多い
3. **コンテキストスイッチ**: Slackでの業務コミュニケーション中に別ツールを開いて検索する手間
4. **情報の一元化**: 複数のツールを横断して情報を探す手間がかかる

## ターゲットユーザーの概要

- 社内の全従業員（エンジニア、ビジネス、バックオフィス）
- 特にSlackを日常的に使用しているチームメンバー
- 社内ナレッジを頻繁に参照する必要がある人

## 実装したい主要機能

### 1. Bedrock Agent（中核）
- Amazon Bedrock Agentによる自然言語での質問応答
- RAGナレッジベースによる社内ナレッジ検索
- 回答のソース（出典）表示

### 2. RAGナレッジベース
- **データソース1: Notion** - 社内Wikiやドキュメント（Notion MCP経由でS3に同期）
- **データソース2: S3** - PDF、Markdown、テキストファイル等のドキュメント
- **ベクトルデータベース: S3 Vectors** - ベクトルデータの格納先としてAmazon S3 Vectorsを使用
- 定期的なデータ同期・インデックス更新

### 3. Slack連携
- Slackアプリとしての動作
- メンション or スラッシュコマンドでの質問受付
- スレッド内での対話
- API Gateway + Lambda によるSlack Events API連携

### 4. セキュリティ
- IAMロール・ポリシーの最小権限設計
- 暗号化（保管時・転送時）
- VPCエンドポイント経由でのAWSサービスアクセス
- Slack Bot Token等のシークレット管理（Secrets Manager）
- CloudTrailによる監査ログ
- WAFによるAPI Gatewayの保護

## MVPの範囲

### MVP（P0）
- Bedrock Agentの構築
- S3をデータソースとしたナレッジベース（S3 Vectors ベクトルDB）
- Slack連携（メンションでの質問応答）
- 基本的なセキュリティ設計（IAM、暗号化、Secrets Manager）

### Phase 2（P1）
- Notionデータソースの追加
- スレッド内での対話サポート
- CloudTrail監査ログ、WAF

### Phase 3（P2）
- 回答品質のフィードバック機能
- 管理者ダッシュボード
- 多言語対応
- カスタムプロンプトテンプレート

## 技術スタック

- **IaC**: Terraform (AWS Provider + AWSCC Provider)
- **AI/ML**: Amazon Bedrock (Agent, Knowledge Base)
- **ベクトルDB**: Amazon S3 Vectors
- **コンピュート**: AWS Lambda
- **API**: Amazon API Gateway (REST)
- **シークレット管理**: AWS Secrets Manager
- **ストレージ**: Amazon S3
- **監視**: Amazon CloudWatch
- **セキュリティ**: AWS IAM, AWS WAF, AWS KMS, VPC Endpoints
- **外部連携**: Slack API, Notion API
