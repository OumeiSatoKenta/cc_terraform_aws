---
name: aws-architecture-diagram
description: AWSアーキテクチャ構成図をdraw.ioのXML形式で設計・生成する。AWS構成図、インフラ設計図、draw.ioでのAWSアーキテクチャ図の作成に使用。3層アーキテクチャ、VPC設計、マルチAZ構成、サーバーレス構成、マルチVPC構成、PrivateLink接続など、あらゆるAWSアーキテクチャパターンの図を作成する場合にトリガーされる。「構成図を書いて」「アーキテクチャ図を作って」「draw.ioでAWSの図を」「インフラ構成を図にして」「AWSの設計図を描いて」などのリクエストに対応する。
allowed-tools: Read, Write, Bash, mcp__awslabs_aws-documentation-mcp-server__search_documentation, mcp__awslabs_aws-documentation-mcp-server__read_documentation, mcp__awslabs_aws-documentation-mcp-server__recommend, WebSearch, WebFetch
---

# AWS Architecture Diagram Generator

AWSアーキテクチャ構成図をdraw.io XML形式で設計・生成するスキル。

## ワークフロー

### Phase 1: 設計（Design First）
**図を描く前に必ずアーキテクチャ設計を行う。**
- **AWS Documentation MCP** でベストプラクティス・リファレンスアーキテクチャを調査
- ユーザー要件に基づきサービス構成・ネットワーク設計を策定
- 設計案をユーザーに提示し、承認を得てから図の作成に進む

### Phase 2: 図の生成（Diagram Generation）
設計承認後、ガイドに従いdraw.io XMLを生成し、ローカルファイルとして保存する。
- `docs/diagrams/` ディレクトリに `.drawio` 拡張子のXMLファイルを `Write` ツールで作成
- ファイル名は内容を表す英語のケバブケース（例: `three-tier-web-app.drawio`）
- ガイド `./guide.md` に従いXMLを構築

### Phase 3: レビュー・修正（Iterate）
ユーザーフィードバックに基づき修正を繰り返す。
- 矢印経路・コンポーネント配置・グループ境界の横断を確認
- 不明点はAWS公式ドキュメントで確認してから修正
- 修正時は同じファイルを上書き保存する

## ガイドの参照

図を生成する際は、必ず以下のガイドを参照すること:
- ガイド: ./guide.md
