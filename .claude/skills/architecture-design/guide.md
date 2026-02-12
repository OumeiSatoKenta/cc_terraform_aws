# アーキテクチャ設計ガイド

## 基本原則

### 1. 技術選定には理由を明記

**悪い例**:
```
- Node.js
- TypeScript
```

**良い例**:
```
- Node.js v24.11.0 (LTS)
  - 2026年4月までの長期サポート保証により、本番環境での安定稼働が期待できる
  - 非同期I/O処理に優れ、APIサーバーとして高いパフォーマンスを発揮
  - npmエコシステムが充実しており、必要なライブラリの入手が容易

- TypeScript 5.x
  - 静的型付けによりコンパイル時にバグを検出でき、保守性が向上
  - IDEの補完機能が強力で、開発効率が高い
  - チーム開発における型定義の共有により、コードの可読性と品質が担保される

- npm 11.x
  - Node.js v24.11.0に標準搭載されており、別途インストール不要
  - workspaces機能によりモノレポ構成に対応
  - package-lock.jsonによる依存関係の厳密な管理が可能
```

**クロスリファレンスチェック**: 技術仕様（バージョン番号、ベクトル次元数、モデルID等）は、PRDや機能設計書に記載された値と必ず整合性を確認してください。不整合がある場合は、アーキテクチャ設計書の値を正とし、他ドキュメントも合わせて更新してください。

### 2. レイヤー分離の原則

各レイヤーの責務を明確にし、依存関係を一方向に保ちます:

```
UI → Service → Data (OK)
UI ← Service (NG)
UI → Data (NG)
```

### 3. 測定可能な要件

すべてのパフォーマンス要件は測定可能な形で記述します。

## レイヤードアーキテクチャの設計

### 各レイヤーの責務

**UIレイヤー**:
```typescript
// 責務: ユーザー入力の受付とバリデーション
class CLI {
  // OK: サービスレイヤーを呼び出す
  async addTask(title: string) {
    const task = await this.taskService.create({ title });
    console.log(`Created: ${task.id}`);
  }

  // NG: データレイヤーを直接呼び出す
  async addTask(title: string) {
    const task = await this.repository.save({ title }); // ❌
  }
}
```

**サービスレイヤー**:
```typescript
// 責務: ビジネスロジックの実装
class TaskService {
  // ビジネスロジック: 優先度の自動推定
  async create(data: CreateTaskData): Promise<Task> {
    const task = {
      ...data,
      estimatedPriority: this.estimatePriority(data),
    };
    return this.repository.save(task);
  }
}
```

**データレイヤー**:
```typescript
// 責務: データの永続化
class TaskRepository {
  async save(task: Task): Promise<void> {
    await this.storage.write(task);
  }
}
```

## パフォーマンス要件の設定

### 具体的な数値目標

```
コマンド実行時間: 100ms以内(平均的なPC環境で)
└─ 測定方法: console.timeでCLI起動から結果表示まで計測
└─ 測定環境: CPU Core i5相当、メモリ8GB、SSD

タスク一覧表示: 1000件まで1秒以内
└─ 測定方法: 1000件のダミーデータで計測
└─ 許容範囲: 100件で100ms、1000件で1秒、10000件で10秒
```

## セキュリティ設計

### データ保護の3原則

1. **最小権限の原則**
```bash
# ファイルパーミッション
chmod 600 ~/.devtask/tasks.json  # 所有者のみ読み書き
```

2. **入力検証**
```typescript
function validateTitle(title: string): void {
  if (!title || title.length === 0) {
    throw new ValidationError('タイトルは必須です');
  }
  if (title.length > 200) {
    throw new ValidationError('タイトルは200文字以内です');
  }
}
```

3. **機密情報の管理**
```bash
# 環境変数で管理
export DEVTASK_API_KEY="xxxxx"  # コード内にハードコードしない
```

## AWSサービスのリージョンとリソース確認

### リージョン利用可否の確認

リージョン選定時は、使用する全AWSサービスが対象リージョンで利用可能か確認してください。

**確認方法**:
1. AWS Documentation MCP (`search_documentation`) でサービスのリージョン対応状況を検索
2. または Context7 MCP でAWS公式ドキュメントを参照

**記載例**:

| サービス | us-east-1 | ap-northeast-1 | 備考 |
|---------|-----------|----------------|------|
| Bedrock (Claude) | ○ | ○ | モデル可用性はリージョンにより異なる |
| S3 Vectors | ○ | - | プレビュー中、対応リージョン限定 |

### モニタリング設計の記載ルール

アーキテクチャ設計書にモニタリングセクションを含める場合、以下を具体的に定義すること:

1. **CloudWatchアラーム定義**: メトリクス名、統計（Sum/Avg/p95等）、期間、閾値、比較演算子、評価期間を表形式で記載
2. **SNS通知先**: 通知トピック、プロトコル（email/Slack等）、受信者
3. **CloudWatch Dashboard構成**: ウィジェット配置、表示するメトリクスと統計を図示
4. **DLQ/障害対応フロー**: 検知→確認→原因調査→対処の運用手順を段階的に記載

**参考**: [AWS Lambda Best Practices - Metrics and alarms](https://docs.aws.amazon.com/lambda/latest/dg/best-practices.html)、[SQS DLQ Alarms](https://docs.aws.amazon.com/AWSSimpleQueueService/latest/SQSDeveloperGuide/dead-letter-queues-alarms-cloudwatch.html)

### IAMポリシーの記載ルール

セキュリティ設計でIAMポリシーに言及する場合は、抽象的な説明に加えて具体的なJSON例を必ず記載してください。

**プレースホルダの注記**: IAMポリシーJSON内に `${project_name}` 等のTerraformプレースホルダを使用する場合、ドキュメント上部に「実装時に実際の値（`var.project_name`等）に置き換えること」という注記を付けること。純粋なJSONとして検証できないことを明示する。

**悪い例**:
```
Lambda関数にはBedrockへのアクセス権限を付与する
```

**良い例**:
```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Action": [
        "bedrock:InvokeModel",
        "bedrock:InvokeModelWithResponseStream"
      ],
      "Resource": "arn:aws:bedrock:us-east-1::foundation-model/anthropic.claude-*"
    }
  ]
}
```

### 依存関係図の記載ルール

サービス間の依存関係図はMermaid形式で記述してください。テキストベースのASCII図は使用しないでください。

**悪い例**:
```
API GW --> Lambda --> Bedrock
                  --> S3
```

**良い例**:
```mermaid
graph LR
    APIGW[API Gateway] --> Lambda
    Lambda --> Bedrock
    Lambda --> S3
```

## スケーラビリティ設計

### データ増加への対応

**想定データ量**: [例: 10,000件のタスク]

**対策**:
- データのページネーション
- 古いデータのアーカイブ
- インデックスの最適化

```typescript
// アーカイブ機能の例: 古いタスクを別ファイルに移動
class ArchiveService {
  async archiveCompletedTasks(olderThan: Date): Promise<void> {
    const oldTasks = await this.repository.findCompleted(olderThan);
    await this.archiveStorage.save(oldTasks);
    await this.repository.deleteMany(oldTasks.map(t => t.id));
  }
}
```

## 依存関係管理

### バージョン管理方針

```json
{
  "dependencies": {
    "commander": "^11.0.0",  // マイナーバージョンアップは自動
    "chalk": "5.3.0"         // 破壊的変更のリスクがある場合は固定
  },
  "devDependencies": {
    "typescript": "~5.3.0",  // パッチバージョンのみ自動
    "eslint": "^9.0.0"
  }
}
```

**方針**:
- 安定版は固定(^でマイナーバージョンまで許可)
- 破壊的変更のリスクがある場合は完全固定
- devDependenciesはパッチバージョンのみ自動(~)

## チェックリスト

- [ ] すべての技術選定に理由が記載されている
- [ ] レイヤードアーキテクチャが明確に定義されている
- [ ] パフォーマンス要件が測定可能である
- [ ] セキュリティ考慮事項が記載されている
- [ ] スケーラビリティが考慮されている
- [ ] バックアップ戦略が定義されている
- [ ] 依存関係管理のポリシーが明確である
- [ ] テスト戦略が定義されている
- [ ] AWSサービスのリージョン利用可否がMCP等で確認されているか
- [ ] 技術仕様（ベクトル次元数、モデルID等）が他ドキュメント（PRD、機能設計書）と整合しているか
- [ ] IAMポリシー、セキュリティグループ等に具体的なJSON/HCL例が記載されているか
- [ ] 依存関係図がMermaid形式（テキストASCII図ではなく）で記述されているか
- [ ] 公式リソース識別子（モデルID、ARN等）がプロバイダーの公式ドキュメントで確認されているか
- [ ] モニタリング設計にアラーム閾値（メトリクス名、統計、期間、閾値、評価期間）が具体的に定義されているか
- [ ] CloudWatch Dashboard構成（ウィジェット配置、表示メトリクス）が記載されているか
- [ ] SNS通知先とDLQ対応フロー（検知→確認→原因調査→対処）が定義されているか
- [ ] IAMポリシーJSON内のプレースホルダ（`${project_name}`等）にTerraform実装時の置換方法が注記されているか