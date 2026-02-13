# プロダクト要求定義書 (Product Requirements Document)

## プロダクト概要

### 名称
**Bedrock Slack AI Assistant** - 社内ナレッジRAG Slack AIアシスタント基盤

### プロダクトコンセプト
- **ナレッジ統合検索**: Notion・S3に散在する社内ナレッジを統合し、自然言語で即座にアクセス可能にする
- **Slack完結型**: 日常的に使うSlackから離れることなく、メンションで質問するだけで回答を得られる

### プロダクトビジョン
社内の知識を一元的にAIが検索・回答する基盤を提供し、従業員が必要な情報に素早くアクセスできる環境を実現する。
Slackでのコミュニケーションフローを中断させることなく、自然言語での質問に対して、社内ナレッジから高品質な回答を生成する。
Terraformによる完全なIaCで構築し、**完全サーバーレスアーキテクチャ**によりセキュアかつ再現可能で、運用負荷の低いインフラ基盤とする。

### アーキテクチャ方針
- **完全サーバーレス構成**: EC2・ECSなどの常時稼働コンピュートリソースを一切使用しない
- サーバー管理不要、使った分だけの従量課金、自動スケーリング
- 主要コンピュートは全て AWS Lambda で実行
- マネージドサービスを最大限活用（Bedrock, S3 Vectors, API Gateway, SQS, Secrets Manager）

### 目的
- 社内ナレッジへのアクセス時間を短縮する（検索時間の50%以上削減）
- Slackから離れずに情報取得を完結させ、コンテキストスイッチを排除する
- Terraformによるセキュアで再現可能なインフラを提供する

## ターゲットユーザー

### プライマリーペルソナ: 鈴木花子（32歳、プロダクトマネージャー）
- 複数プロジェクトを同時管理、日常的にSlackを使用
- 社内Wiki（Notion）やS3上のドキュメントを頻繁に参照
- 現在の課題: Notion・S3・Google検索を行き来して情報収集に平均20分/回かかる
- 期待する解決策: Slackで質問するだけで、社内ナレッジと最新情報の両方から回答を得たい
- 1日の典型的なワークフロー: Slackでのコミュニケーション(60%) → ドキュメント検索(20%) → ミーティング(20%)

### セカンダリーペルソナ: 田中太郎（28歳、バックエンドエンジニア）
- ターミナルとSlackを中心に作業
- 技術ドキュメント（S3上のPDF・Markdown）を頻繁に参照
- 現在の課題: 社内の設計書やADRがどこにあるか探すのに時間がかかる
- 期待する解決策: Slackで技術的な質問をすると、社内ドキュメントの該当箇所を引用して回答してほしい

## 成功指標（KPI）

### プライマリーKPI
- 月間アクティブユーザー数: 50人以上（3ヶ月後）
- 質問解決率: 80%以上（回答後のSlackフィードバックで「解決した」の割合）
- 平均応答時間: 30秒以内（Bedrock Agent呼び出しからSlack返答まで）

### セカンダリーKPI
- 月間質問数: 500件以上（3ヶ月後）
- ナレッジベースヒット率: 80%以上（回答品質の指標）
- インフラコスト: 月額$500以下（開発環境）

### KPI測定方法
- **月間アクティブユーザー数**: CloudWatch Logsから`invoke_agent`呼び出し時のunique `user_id`を集計
- **質問解決率**: 回答返信時にSlackボタン（「解決した」/「解決しなかった」）を表示し、ユーザーの回答をCloudWatch Logsに記録して集計。未回答は集計対象外
- **平均応答時間**: CloudWatch Metricsで Message Processor Lambda の Duration メトリクスを計測
- **ナレッジベースヒット率**: Bedrock Agent レスポンスの `sourceType` が `KNOWLEDGE_BASE` である割合をCloudWatch Logsから集計

## 機能要件

### コア機能（MVP）

#### 1. Bedrock Agent基盤

**ユーザーストーリー**:
インフラエンジニアとして、Terraformで再現可能なBedrock Agent基盤を構築したい

**受け入れ条件**:
- [ ] `aws_bedrockagent_agent` でBedrock Agentが作成される
- [ ] エージェントの指示文（instruction）にRAG検索の応答ロジックが記述されている
- [ ] Foundation Modelとして推論プロファイル `us.anthropic.claude-sonnet-4-5-20250929-v1:0` が設定されている（オンデマンドスループット非対応のため推論プロファイル経由で使用。us-east-1リージョンで利用可能を確認済み: 2026-02-12）
- [ ] `aws_bedrockagent_agent_alias` でエージェントエイリアスが作成される
- [ ] KMS暗号化が設定されている（`customer_encryption_key_arn`）

**優先度**: P0（必須）

#### 2. RAGナレッジベース（S3データソース + S3 Vectors）

**ユーザーストーリー**:
ユーザーとして、S3に格納されたドキュメント（PDF、Markdown、テキスト）を自然言語で検索したい

**受け入れ条件**:
- [ ] `aws_s3vectors_vector_bucket` でベクトルバケットが作成される（KMS暗号化付き）
- [ ] `aws_s3vectors_index` でベクトルインデックスが作成される（cosine距離メトリック、dimension = 512）
  - **次元数選定理由**: Titan Embed Text v2は256/512/1024次元から選択可能。512次元はストレージコストを1024次元の50%に削減しつつ、社内ナレッジ検索（日本語テキスト中心）において十分な検索精度を維持できるバランス。1024次元は精度向上が限定的（数%程度）な一方、ストレージ・クエリコストが2倍になるため不採用
- [ ] `aws_bedrockagent_knowledge_base` で `storage_configuration.type = "S3_VECTORS"` のナレッジベースが作成される
- [ ] `aws_bedrockagent_data_source` で S3データソースが設定される
- [ ] チャンキング設定（SEMANTIC or FIXED_SIZE）が適切に構成される
- [ ] `aws_bedrockagent_agent_knowledge_base_association` でAgentとナレッジベースが関連付けされる

**優先度**: P0（必須）

#### 3. Slack連携

**ユーザーストーリー**:
ユーザーとして、SlackでBotにメンションして質問すると、回答がスレッドに返信されてほしい

**受け入れ条件**:
- [ ] `aws_apigatewayv2_api` (HTTP API)でSlack Events APIのエンドポイントが作成される
- [ ] `aws_lambda_function` でSlackイベントハンドラーが作成される（Python 3.12、Slack Bolt）
- [ ] Slack ack応答: 即座にack → SQS経由で非同期処理（コールドスタート時は3秒超過の可能性あり、Slackリトライに対する冪等性を担保）
- [ ] `aws_sqs_queue` でメッセージキューが作成される（DLQ付き）
- [ ] Slack Bot Token / Signing Secretが `aws_secretsmanager_secret` で管理される

**優先度**: P0（必須）

#### 4. セキュリティ基盤

**ユーザーストーリー**:
セキュリティエンジニアとして、最小権限の原則に基づいたセキュアなインフラを構築したい

**受け入れ条件（MVP: P0）**:
- [ ] Bedrock Agent実行ロールに最小権限のIAMポリシーが設定される（`sts:AssumeRole` のConditionで `aws:SourceAccount` 制限）
- [ ] Knowledge Base実行ロールに最小権限のIAMポリシーが設定される
- [ ] Lambda実行ロールに最小権限のIAMポリシーが設定される
- [ ] 全S3バケットでパブリックアクセスブロックが有効
- [ ] 全S3バケットでKMS暗号化が有効
- [ ] `aws_kms_key` で専用のKMSキーが作成される（キーローテーション有効）
- [ ] `aws_secretsmanager_secret` でシークレットがKMS暗号化付きで管理される
- [ ] Slack署名検証によるリクエスト認証

**受け入れ条件（Phase 2: P1）**:
- [ ] WAF (`aws_wafv2_web_acl`) でAPI Gatewayが保護される（レートリミット、マネージドルール）
- [ ] CloudTrailでBedrock API呼び出しの監査ログが有効
- [ ] VPCエンドポイント追加によるコスト最適化（トラフィック増加時）

**受け入れ条件（将来: P2）**:
- [ ] GuardDuty による脅威検出
- [ ] Security Hub によるコンプライアンス監査

**優先度**: P0（MVPセキュリティ）/ P1（Phase 2セキュリティ強化）

### Phase 2 機能（P1）

#### 5. Notionデータソース連携（Notion API経由S3同期）

**ユーザーストーリー**:
ユーザーとして、Notion上の社内Wikiの内容もRAGで検索できるようにしたい

**受け入れ条件**:
- [ ] Notion公式API（notion-client SDK）を使用してNotionデータを取得する
- [ ] Lambda関数がNotion API経由でNotionページ・データベースをS3にエクスポート同期する
- [ ] EventBridge Schedulerで定期同期（6時間ごと = 1日4回）が実行される。頻度選定理由: 社内Wikiの更新頻度は平均1日数回程度であり、6時間間隔で十分な鮮度を確保しつつLambda実行コストとNotion APIコール数を最適化する
- [ ] Notion APIトークンがSecrets Managerで管理される
- [ ] 同期されたMarkdownデータがS3に格納され、Bedrockナレッジベースのデータソースとしてインジェストされる
- [ ] Notion API呼び出しはLambda関数内でnotion-client SDKを使用して直接実行される（完全サーバーレス構成に準拠）

**優先度**: P1（重要）

#### 6. スレッド対話サポート

**ユーザーストーリー**:
ユーザーとして、スレッド内で会話を続けて、追加の質問をしたい

**受け入れ条件**:
- [ ] Bedrock Agentのセッション管理を使用して、スレッド内の会話コンテキストが維持される
- [ ] `memory_configuration` でセッションサマリーが有効化される

**優先度**: P1（重要）

### 将来的な機能（Post-MVP）

#### 7. 回答品質フィードバック

Slackのリアクション（👍/👎）で回答品質のフィードバックを収集し、DynamoDBに保存する。

**優先度**: P2（できれば）

#### 8. 管理者ダッシュボード

CloudWatch Dashboardで質問数、応答時間、エラー率、コストを可視化する。

**優先度**: P2（できれば）

## 非機能要件

### パフォーマンス
- API Gateway → Lambda のレイテンシ: ウォーム時500ms以内、コールドスタート時3-5秒（Slack ack応答）
- Bedrock Agent呼び出し → 回答生成: 30秒以内
- ナレッジベースのベクトル検索: 5秒以内
- コールドスタート時のSlackリトライ: 冪等性を担保し重複処理を防止

### ユーザビリティ
- Slackでのメンション1つで質問が完了する
- 回答にソース（出典URL）が含まれる
- エラー時にユーザーフレンドリーなメッセージが返される

### 信頼性
- SQS DLQ でメッセージ損失ゼロ
- Lambda の同時実行数制限によるスロットリング保護
- Bedrock Agent のタイムアウト設定（`idle_session_ttl_in_seconds`）

### セキュリティ
- 全データの暗号化（KMS、保管時・転送時）
- IAM最小権限の原則
- Secrets Managerによるシークレット管理
- WAFによるAPI Gateway保護（レートリミット、IP制限）
- S3バケットのパブリックアクセスブロック
- CloudTrail監査ログ
- Slack署名検証によるリクエスト認証

### スケーラビリティ
- Lambda同時実行数: 最大100（調整可能）
- SQSキュー: 自動スケーリング
- S3 Vectors: マネージドスケーリング

## 技術スタック

| カテゴリ | サービス | 用途 |
|---|---|---|
| IaC | Terraform (AWS Provider) | インフラ全体の管理 |
| AI/ML | Amazon Bedrock Agent | エージェントオーケストレーション |
| AI/ML | Amazon Bedrock Knowledge Base | RAG検索 |
| Embedding | Amazon Titan Embed Text v2 | テキスト埋め込み |
| Foundation Model | Anthropic Claude 4.5 Sonnet | テキスト生成（将来的にHaikuへのルーティング検討、コスト試算書参照） |
| ベクトルDB | Amazon S3 Vectors | ベクトルデータ格納 |
| コンピュート | AWS Lambda (Python 3.12) | イベント処理・API実行 |
| API | Amazon API Gateway (HTTP API) | Slack Webhook受信 |
| キュー | Amazon SQS | 非同期メッセージ処理 |
| ストレージ | Amazon S3 | ドキュメント格納 |
| シークレット | AWS Secrets Manager | トークン・API Key管理 |
| 暗号化 | AWS KMS | 暗号鍵管理 |
| WAF | AWS WAF v2 | API Gateway保護 |
| 監視 | Amazon CloudWatch | ログ・メトリクス |
| 監査 | AWS CloudTrail | API監査ログ |
| 外部連携 | Slack API (Events API + Web API) | チャット連携 |
| 外部連携 | Notion API | ナレッジソース |

## Terraformリソース一覧（主要）

| # | Terraform Resource | 数量 | 用途 |
|---|---|---|---|
| 1 | `aws_bedrockagent_agent` | 1 | Bedrock Agent |
| 2 | `aws_bedrockagent_agent_alias` | 1 | Agent Alias |
| 3 | `aws_bedrockagent_knowledge_base` | 1 | ナレッジベース |
| 4 | `aws_bedrockagent_data_source` | 1 | S3データソース |
| 5 | `aws_bedrockagent_agent_knowledge_base_association` | 1 | Agent-KB関連付け |
| 6 | `aws_s3vectors_vector_bucket` | 1 | ベクトルバケット |
| 7 | `aws_s3vectors_index` | 1 | ベクトルインデックス |
| 8 | `aws_s3_bucket` | 1 | ドキュメント格納 |
| 9 | `aws_lambda_function` | 3 | Slack Handler・Message Processor・Notion Sync |
| 10 | `aws_apigatewayv2_api` | 1 | HTTP API |
| 11 | `aws_sqs_queue` | 2 | メッセージキュー + DLQ |
| 12 | `aws_kms_key` | 1 | 暗号鍵 |
| 13 | `aws_secretsmanager_secret` | 2 | Slack・Notion |
| 14 | `aws_iam_role` | 5 | 各サービス実行ロール |
| 15 | `aws_wafv2_web_acl` | 1 | WAF |
| 16 | `aws_cloudwatch_log_group` | 3 | ログ |
| 17 | `aws_dynamodb_table` | 1 | Idempotency Store（Slack Handler冪等性保証、Powertools for AWS Lambda使用） |

## スコープ外

明示的にスコープ外とする項目:
- VPC構成（MVPではVPCレスで構築。Phase 2以降でコンプライアンス要件または全社展開時にVPC + VPC Endpoints構成へ移行を検討。追加コスト約$30-50/月、詳細はコスト試算書参照）
- マルチリージョン構成
- カスタムドメイン設定
- CI/CDパイプライン構築
- Slack以外のチャットツール連携（Teams、Discord等）
- ファインチューニング・カスタムモデルトレーニング
- マルチテナント構成
