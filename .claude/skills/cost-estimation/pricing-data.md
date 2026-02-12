# AWS料金データ (Pricing Data Cache)

このファイルはAWS公式料金ページから取得した料金情報のキャッシュです。
各項目の `更新日` が **3ヶ月以上前** の場合、Web検索で最新情報を取得し、このファイルを更新してください。

**最終更新日**: 2026-02-11
**リージョン**: us-east-1 (N. Virginia)

---

## コンピュート

### AWS Lambda

**更新日**: 2026-02-11
**ソース**: https://aws.amazon.com/lambda/pricing/

| 項目 | 料金 |
|------|------|
| リクエスト料金 | $0.20 / 100万リクエスト |
| コンピュート (x86) | $0.0000166667 / GB-秒 |
| コンピュート (ARM/Graviton) | $0.0000133334 / GB-秒 (x86比 20%安) |
| 無料枠 | 100万リクエスト + 40万GB-秒 / 月 |

**計算式**:
```
コスト = (呼び出し回数 / 1,000,000 × $0.20) + (呼び出し回数 × 実行秒数 × メモリGB × $0.0000166667)
```

---

## AI/ML

### Amazon Bedrock - Claude 4.5 Sonnet (anthropic.claude-sonnet-4-5-v1)

**更新日**: 2026-02-11
**ソース**: https://aws.amazon.com/bedrock/pricing/

| 項目 | 料金 |
|------|------|
| 入力トークン (グローバル) | $3.00 / 100万トークン |
| 出力トークン (グローバル) | $15.00 / 100万トークン |
| 入力トークン (200K超) | $6.60 / 100万トークン |
| 出力トークン (200K超) | $24.75 / 100万トークン |
| リージョナルエンドポイント | グローバル比 +10% プレミアム |
| Prompt Caching | 最大90%削減 |
| Batch推論 | 50%削減 |

**注意**: Bedrock Agentは1質問あたり2-3回モデルを呼び出す。InvokeAgent API自体の課金はなく、内部のモデル呼び出しトークン数で課金される。

### Amazon Bedrock - Claude Haiku 4.5 (anthropic.claude-haiku-4-5-v1)

**更新日**: 2026-02-11
**ソース**: https://aws.amazon.com/bedrock/pricing/

| 項目 | 料金 |
|------|------|
| 入力トークン | $0.80 / 100万トークン |
| 出力トークン | $4.00 / 100万トークン |

### Amazon Bedrock - Titan Embed Text v2 (amazon.titan-embed-text-v2:0)

**更新日**: 2026-02-11
**ソース**: https://aws.amazon.com/bedrock/pricing/

| 項目 | 料金 |
|------|------|
| 入力トークン | $0.02 / 100万トークン ($0.00011 / 1Kトークン) |
| 出力 | なし（Embeddingモデルのため出力トークン課金なし） |
| 次元数 | 1024 (デフォルト) |

### Amazon Bedrock - Knowledge Base / Agent

**更新日**: 2026-02-11
**ソース**: https://aws.amazon.com/bedrock/pricing/

| 項目 | 料金 |
|------|------|
| Knowledge Base API | 追加課金なし（使用するモデルとベクトルDBの料金のみ） |
| Agent API (InvokeAgent) | 追加課金なし（内部のモデル呼び出しトークンで課金） |
| Data Source Ingestion | 追加課金なし（Embeddingモデルのトークン課金のみ） |

---

## ストレージ

### Amazon S3 (Standard)

**更新日**: 2026-02-11
**ソース**: https://aws.amazon.com/s3/pricing/

| 項目 | 料金 |
|------|------|
| ストレージ (最初の50TB) | $0.023 / GB / 月 |
| PUT, COPY, POST, LIST | $0.005 / 1,000リクエスト |
| GET, SELECT | $0.0004 / 1,000リクエスト |
| データ転送 (インターネット向け) | $0.09 / GB (最初の10TB) |
| データ転送 (同一リージョン) | 無料 |
| 無料枠 | 5GB + 20,000 GET + 2,000 PUT (12ヶ月) |

### Amazon S3 Vectors

**更新日**: 2026-02-11
**ソース**: https://aws.amazon.com/s3/pricing/

| 項目 | 料金 |
|------|------|
| ストレージ | $0.06 / GB / 月 |
| PUT (アップロード) | $0.20 / GB (論理サイズ) |
| クエリ API | $2.50 / 100万クエリ |
| クエリデータスキャン (最初の100K) | $0.004 / TB |
| クエリデータスキャン (100K-250K) | $0.002 / TB |

**サイズ計算**: 1ベクトル (1024次元, float32) = 4KB

---

## ネットワーク

### Amazon API Gateway (HTTP API)

**更新日**: 2026-02-11
**ソース**: https://aws.amazon.com/api-gateway/pricing/

| 項目 | 料金 |
|------|------|
| リクエスト (最初の300M) | $1.00 / 100万リクエスト |
| リクエスト (300M超) | $0.90 / 100万リクエスト |
| 無料枠 | 100万 HTTP APIコール / 月 (12ヶ月) |

**比較**: REST API は $3.50/100万（HTTP APIの3.5倍）

### Amazon SQS (Standard Queue)

**更新日**: 2026-02-11
**ソース**: https://aws.amazon.com/sqs/pricing/

| 項目 | 料金 |
|------|------|
| リクエスト (最初の100B) | $0.40 / 100万リクエスト |
| リクエスト (100B-200B) | $0.35 / 100万リクエスト |
| 無料枠 | 100万リクエスト / 月 (常時) |

**注意**: 1リクエスト = SendMessage, ReceiveMessage, DeleteMessage等。1質問で3リクエスト消費。

### Amazon EventBridge Scheduler

**更新日**: 2026-02-11
**ソース**: https://aws.amazon.com/eventbridge/pricing/

| 項目 | 料金 |
|------|------|
| 呼び出し | $1.00 / 100万呼び出し |
| 無料枠 | 1,400万呼び出し / 月 (常時) |

---

## セキュリティ

### AWS KMS

**更新日**: 2026-02-11
**ソース**: https://aws.amazon.com/kms/pricing/

| 項目 | 料金 |
|------|------|
| CMK (カスタマーマネージドキー) | $1.00 / キー / 月 |
| キーローテーション (1-2回目) | +$1.00 / キー / 月 |
| 対称キー操作 (Encrypt, Decrypt, GenerateDataKey) | $0.03 / 10,000リクエスト |
| 無料枠 | 20,000リクエスト / 月 |

**コスト削減**: S3 Bucket Keyを有効にするとKMS API呼び出しを最大99%削減可能。

### AWS WAF v2

**更新日**: 2026-02-11
**ソース**: https://aws.amazon.com/waf/pricing/

| 項目 | 料金 |
|------|------|
| Web ACL | $5.00 / ACL / 月 |
| ルール | $1.00 / ルール / 月 |
| リクエスト検査 | $0.60 / 100万リクエスト |
| マネージドルールグループ | $1.00 / ルール / 月 (ルールとして計上) |

**最低コスト例**: 1 ACL + 3ルール = $5.00 + $3.00 = $8.00/月 (固定)

### AWS Secrets Manager

**更新日**: 2026-02-11
**ソース**: https://aws.amazon.com/secrets-manager/pricing/

| 項目 | 料金 |
|------|------|
| シークレット保管 | $0.40 / シークレット / 月 |
| API呼び出し | $0.05 / 10,000リクエスト |

---

## 監視

### Amazon CloudWatch

**更新日**: 2026-02-11
**ソース**: https://aws.amazon.com/cloudwatch/pricing/

| 項目 | 料金 |
|------|------|
| ログ取り込み (Standard) | $0.50 / GB |
| ログ取り込み (Infrequent Access) | $0.25 / GB |
| ログ保存 | $0.03 / GB / 月 |
| カスタムメトリクス | $0.30 / メトリクス / 月 (最初の10,000) |
| アラーム (Standard) | $0.10 / アラーム / 月 |
| ダッシュボード | $3.00 / ダッシュボード / 月 |
| Logs Insights クエリ | $0.005 / GB スキャン |
| 無料枠 | 10メトリクス + 5GBログ取り込み + 5GBログ保存 |

### AWS CloudTrail

**更新日**: 2026-02-11
**ソース**: https://docs.aws.amazon.com/awscloudtrail/latest/userguide/cloudtrail-pricing.html

| 項目 | 料金 |
|------|------|
| 管理イベント (最初のトレイル) | 無料 |
| 管理イベント (追加トレイル) | $2.00 / 100,000イベント |
| データイベント | $0.10 / 100,000イベント |
| Insights イベント | $0.35 / 100,000イベント |
