# AWS Architecture Diagram ガイド

## 基本原則

### 1. 設計ファースト
図を描く前に必ずアーキテクチャ設計を行う。
- **AWS Documentation MCP** (`search_documentation`, `read_documentation`) でベストプラクティスを調査
- AWS Well-Architected Framework に準拠した設計を策定
- 設計案をユーザーに提示し、承認を得てから図の作成に進む

### 2. ツール活用
- **AWS Documentation MCP**: サービス仕様・ベストプラクティスの調査
- **Write ツール**: 生成したXMLを `docs/diagrams/` に `.drawio` ファイルとして保存（draw.ioデスクトップアプリやVSCode拡張で開ける）
- 外部サービス（TiDB等）は **WebSearch / WebFetch** で公式ドキュメントを調査

### 3. 図のシンプルさ
- 複雑すぎる図にしない
- 図形間のスペースを十分にとる
- 関連コンポーネントは近接配置して矢印を短く保つ

---

## XML基本構造

```xml
<mxfile host="65bd71144e">
    <diagram id="diagram-id" name="AWS Architecture">
        <mxGraphModel dx="1422" dy="762" grid="1" gridSize="10" guides="1" tooltips="1" connect="1" arrows="1" fold="1" page="1" pageScale="1" pageWidth="1600" pageHeight="1200" math="0" shadow="0">
            <root>
                <mxCell id="0"/>
                <mxCell id="1" parent="0"/>

                <!-- ここにコンポーネントを配置 -->

            </root>
        </mxGraphModel>
    </diagram>
</mxfile>
```

**pageWidth / pageHeight の目安**:
- 小規模（サービス5個以下）: 1169 x 827
- 中規模（サービス10〜20個）: 1600 x 1200
- 大規模（マルチVPC等）: 1900 x 1400

---

## グループ階層とネスト

入れ子構造: **AWS Cloud > Region > VPC > Availability Zone > Subnet**

子要素の座標は親の左上からの相対座標で指定する。すべてのグループは基本 `fillColor=none`（背景透明）。

### AWS Cloud
```xml
<mxCell id="cloud" value="AWS Cloud" style="points=[[0,0],[0.25,0],[0.5,0],[0.75,0],[1,0],[1,0.25],[1,0.5],[1,0.75],[1,1],[0.75,1],[0.5,1],[0.25,1],[0,1],[0,0.75],[0,0.5],[0,0.25]];outlineConnect=0;gradientColor=none;html=1;whiteSpace=wrap;fontSize=12;fontStyle=0;container=1;pointerEvents=0;collapsible=0;recursiveResize=0;shape=mxgraph.aws4.group;grIcon=mxgraph.aws4.group_aws_cloud_alt;strokeColor=#232F3E;fillColor=none;verticalAlign=top;align=left;spacingLeft=30;fontColor=#232F3E;dashed=0;" vertex="1" parent="1">
    <mxGeometry x="150" y="80" width="1300" height="900" as="geometry"/>
</mxCell>
```

### Region
```xml
<mxCell id="region" value="ap-northeast-1" style="points=[[0,0],[0.25,0],[0.5,0],[0.75,0],[1,0],[1,0.25],[1,0.5],[1,0.75],[1,1],[0.75,1],[0.5,1],[0.25,1],[0,1],[0,0.75],[0,0.5],[0,0.25]];outlineConnect=0;gradientColor=none;html=1;whiteSpace=wrap;fontSize=12;fontStyle=0;container=1;pointerEvents=0;collapsible=0;recursiveResize=0;shape=mxgraph.aws4.group;grIcon=mxgraph.aws4.group_region;strokeColor=#00A4A6;fillColor=none;verticalAlign=top;align=left;spacingLeft=30;fontColor=#147EBA;dashed=1;" vertex="1" parent="cloud">
    <mxGeometry x="20" y="40" width="1260" height="840" as="geometry"/>
</mxCell>
```

### VPC
```xml
<mxCell id="vpc" value="VPC (10.0.0.0/16)" style="points=[[0,0],[0.25,0],[0.5,0],[0.75,0],[1,0],[1,0.25],[1,0.5],[1,0.75],[1,1],[0.75,1],[0.5,1],[0.25,1],[0,1],[0,0.75],[0,0.5],[0,0.25]];outlineConnect=0;gradientColor=none;html=1;whiteSpace=wrap;fontSize=12;fontStyle=0;container=1;pointerEvents=0;collapsible=0;recursiveResize=0;shape=mxgraph.aws4.group;grIcon=mxgraph.aws4.group_vpc2;strokeColor=#8C4FFF;fillColor=none;verticalAlign=top;align=left;spacingLeft=30;fontColor=#AAB7B8;dashed=0;" vertex="1" parent="region">
    <mxGeometry x="20" y="130" width="600" height="680" as="geometry"/>
</mxCell>
```

### Availability Zone
```xml
<mxCell id="az-a" value="AZ-a" style="fillColor=none;strokeColor=#147EBA;dashed=1;verticalAlign=top;fontStyle=0;fontColor=#147EBA;whiteSpace=wrap;html=1;container=1;pointerEvents=0;collapsible=0;recursiveResize=0;" vertex="1" parent="vpc">
    <mxGeometry x="20" y="40" width="270" height="620" as="geometry"/>
</mxCell>
```

### Public Subnet / Private Subnet
```xml
<!-- Public Subnet: 緑系 -->
<mxCell id="pub-sub-a" value="Public Subnet (10.0.1.0/24)" style="points=[[0,0],[0.25,0],[0.5,0],[0.75,0],[1,0],[1,0.25],[1,0.5],[1,0.75],[1,1],[0.75,1],[0.5,1],[0.25,1],[0,1],[0,0.75],[0,0.5],[0,0.25]];outlineConnect=0;gradientColor=none;html=1;whiteSpace=wrap;fontSize=12;fontStyle=0;container=1;pointerEvents=0;collapsible=0;recursiveResize=0;shape=mxgraph.aws4.group;grIcon=mxgraph.aws4.group_security_group;grStroke=0;strokeColor=#7AA116;fillColor=none;verticalAlign=top;align=left;spacingLeft=30;fontColor=#248814;dashed=0;" vertex="1" parent="az-a">
    <mxGeometry x="10" y="30" width="250" height="200" as="geometry"/>
</mxCell>

<!-- Private Subnet: 青系 -->
<mxCell id="priv-sub-a" value="Private Subnet (10.0.10.0/24)" style="points=[[0,0],[0.25,0],[0.5,0],[0.75,0],[1,0],[1,0.25],[1,0.5],[1,0.75],[1,1],[0.75,1],[0.5,1],[0.25,1],[0,1],[0,0.75],[0,0.5],[0,0.25]];outlineConnect=0;gradientColor=none;html=1;whiteSpace=wrap;fontSize=12;fontStyle=0;container=1;pointerEvents=0;collapsible=0;recursiveResize=0;shape=mxgraph.aws4.group;grIcon=mxgraph.aws4.group_security_group;grStroke=0;strokeColor=#147EBA;fillColor=none;verticalAlign=top;align=left;spacingLeft=30;fontColor=#147EBA;dashed=0;" vertex="1" parent="az-a">
    <mxGeometry x="10" y="250" width="250" height="350" as="geometry"/>
</mxCell>
```

**サブネットに背景色を付ける場合**:
- Public Subnet: `fillColor=#E9F3E6`（薄い緑）
- Private Subnet: `fillColor=#E6F6F7`（薄い青）

---

## エッジサービスの配置ルール

| サービス | 配置場所 |
|---------|---------|
| Route 53 | AWS Cloud 直下（Regionの外） |
| CloudFront | AWS Cloud 直下 または Region内VPC上部 |
| WAF | CloudFrontに付随 |
| ACM | CloudFrontと同じ階層 |
| S3 (静的) | Region内VPC外 |
| IGW | VPCの上端ボーダー |

**重要なルール**:
- すべてのAWSサービスは AWS Cloud 枠内に配置する
- 矢印が Region 枠や VPC 枠を不自然に横切らないよう配置を工夫する
  - 例: Internet → Route 53 の矢印が Region を横切る場合 → Route 53 を Region 外に配置するか、水平方向に矢印を引く
- Internet Gateway は VPC の上端ボーダーに配置し、外部トラフィックの VPC 流入口として表現する

```xml
<!-- Internet Gateway: VPCの上端に配置 -->
<mxCell id="igw" value="IGW" style="sketch=0;outlineConnect=0;fontColor=#232F3E;gradientColor=none;fillColor=#8C4FFF;strokeColor=none;dashed=0;verticalLabelPosition=bottom;verticalAlign=top;align=center;html=1;fontSize=12;fontStyle=0;aspect=fixed;pointerEvents=1;shape=mxgraph.aws4.internet_gateway;" vertex="1" parent="region">
    <mxGeometry x="286" y="118" width="48" height="48" as="geometry"/>
</mxCell>
```

---

## サービスアイコンのスタイル

全アイコン共通スタイル:
```
sketch=0;outlineConnect=0;fontColor=#232F3E;gradientColor=none;strokeColor=none;dashed=0;verticalLabelPosition=bottom;verticalAlign=top;align=center;html=1;fontSize=12;fontStyle=0;aspect=fixed;pointerEvents=1
```

### ネットワーク・配信系（紫 #8C4FFF）
```xml
<mxCell id="route53" value="Route 53" style="sketch=0;outlineConnect=0;fontColor=#232F3E;gradientColor=none;fillColor=#8C4FFF;strokeColor=none;dashed=0;verticalLabelPosition=bottom;verticalAlign=top;align=center;html=1;fontSize=12;fontStyle=0;aspect=fixed;pointerEvents=1;shape=mxgraph.aws4.resourceIcon;resIcon=mxgraph.aws4.route_53;" vertex="1" parent="cloud">
    <mxGeometry x="80" y="40" width="48" height="48" as="geometry"/>
</mxCell>

<mxCell id="cloudfront" value="CloudFront" style="sketch=0;outlineConnect=0;fontColor=#232F3E;gradientColor=none;fillColor=#8C4FFF;strokeColor=none;dashed=0;verticalLabelPosition=bottom;verticalAlign=top;align=center;html=1;fontSize=12;fontStyle=0;aspect=fixed;pointerEvents=1;shape=mxgraph.aws4.cloudfront;" vertex="1" parent="cloud">
    <mxGeometry x="200" y="40" width="48" height="48" as="geometry"/>
</mxCell>

<mxCell id="nat-gw" value="NAT GW" style="sketch=0;outlineConnect=0;fontColor=#232F3E;gradientColor=none;fillColor=#8C4FFF;strokeColor=none;dashed=0;verticalLabelPosition=bottom;verticalAlign=top;align=center;html=1;fontSize=12;fontStyle=0;aspect=fixed;pointerEvents=1;shape=mxgraph.aws4.nat_gateway;" vertex="1" parent="pub-sub-a">
    <mxGeometry x="100" y="40" width="48" height="48" as="geometry"/>
</mxCell>
```

### コンピュート系（橙 #D45B07）
```xml
<mxCell id="ec2" value="EC2" style="sketch=0;outlineConnect=0;fontColor=#232F3E;gradientColor=none;fillColor=#D45B07;strokeColor=none;dashed=0;verticalLabelPosition=bottom;verticalAlign=top;align=center;html=1;fontSize=12;fontStyle=0;aspect=fixed;pointerEvents=1;shape=mxgraph.aws4.instance2;" vertex="1" parent="priv-sub-a">
    <mxGeometry x="40" y="60" width="48" height="48" as="geometry"/>
</mxCell>
```

### ロードバランサー系（紫 #4D27AA）
```xml
<mxCell id="alb" value="ALB" style="sketch=0;outlineConnect=0;fontColor=#232F3E;gradientColor=none;fillColor=#4D27AA;strokeColor=none;dashed=0;verticalLabelPosition=bottom;verticalAlign=top;align=center;html=1;fontSize=12;fontStyle=0;aspect=fixed;pointerEvents=1;shape=mxgraph.aws4.application_load_balancer;" vertex="1" parent="pub-sub-a">
    <mxGeometry x="30" y="40" width="48" height="48" as="geometry"/>
</mxCell>

<mxCell id="nlb" value="NLB" style="sketch=0;outlineConnect=0;fontColor=#232F3E;gradientColor=none;fillColor=#4D27AA;strokeColor=none;dashed=0;verticalLabelPosition=bottom;verticalAlign=top;align=center;html=1;fontSize=12;fontStyle=0;aspect=fixed;pointerEvents=1;shape=mxgraph.aws4.network_load_balancer;" vertex="1" parent="priv-sub-a">
    <mxGeometry x="30" y="40" width="48" height="48" as="geometry"/>
</mxCell>
```

### データベース・キャッシュ系（紫 #C925D1）
```xml
<mxCell id="rds" value="RDS" style="sketch=0;outlineConnect=0;fontColor=#232F3E;gradientColor=none;fillColor=#C925D1;strokeColor=none;dashed=0;verticalLabelPosition=bottom;verticalAlign=top;align=center;html=1;fontSize=12;fontStyle=0;aspect=fixed;pointerEvents=1;shape=mxgraph.aws4.rds;" vertex="1" parent="priv-sub-a">
    <mxGeometry x="100" y="200" width="48" height="48" as="geometry"/>
</mxCell>

<mxCell id="elasticache" value="ElastiCache" style="sketch=0;outlineConnect=0;fontColor=#232F3E;gradientColor=none;fillColor=#C925D1;strokeColor=none;dashed=0;verticalLabelPosition=bottom;verticalAlign=top;align=center;html=1;fontSize=12;fontStyle=0;aspect=fixed;pointerEvents=1;shape=mxgraph.aws4.elasticache;" vertex="1" parent="priv-sub-a">
    <mxGeometry x="100" y="100" width="48" height="48" as="geometry"/>
</mxCell>
```

### ストレージ系（緑 #3F8624）
```xml
<mxCell id="s3" value="S3 Bucket" style="sketch=0;outlineConnect=0;fontColor=#232F3E;gradientColor=none;fillColor=#3F8624;strokeColor=none;dashed=0;verticalLabelPosition=bottom;verticalAlign=top;align=center;html=1;fontSize=12;fontStyle=0;aspect=fixed;pointerEvents=1;shape=mxgraph.aws4.s3;" vertex="1" parent="region">
    <mxGeometry x="500" y="50" width="48" height="48" as="geometry"/>
</mxCell>
```

### セキュリティ系（赤 #DD344C / #BF0816）
```xml
<mxCell id="waf" value="WAF" style="sketch=0;outlineConnect=0;fontColor=#232F3E;gradientColor=none;fillColor=#DD344C;strokeColor=none;dashed=0;verticalLabelPosition=bottom;verticalAlign=top;align=center;html=1;fontSize=12;fontStyle=0;aspect=fixed;pointerEvents=1;shape=mxgraph.aws4.waf;" vertex="1" parent="cloud">
    <mxGeometry x="320" y="40" width="48" height="48" as="geometry"/>
</mxCell>

<mxCell id="acm" value="ACM" style="sketch=0;outlineConnect=0;fontColor=#232F3E;gradientColor=none;fillColor=#DD344C;strokeColor=none;dashed=0;verticalLabelPosition=bottom;verticalAlign=top;align=center;html=1;fontSize=12;fontStyle=0;aspect=fixed;pointerEvents=1;shape=mxgraph.aws4.resourceIcon;resIcon=mxgraph.aws4.certificate_manager;" vertex="1" parent="cloud">
    <mxGeometry x="440" y="40" width="48" height="48" as="geometry"/>
</mxCell>
```

### 外部ユーザー
```xml
<mxCell id="users" value="Users" style="sketch=0;outlineConnect=0;fontColor=#232F3E;gradientColor=none;fillColor=#232F3D;strokeColor=none;dashed=0;verticalLabelPosition=bottom;verticalAlign=top;align=center;html=1;fontSize=12;fontStyle=0;aspect=fixed;pointerEvents=1;shape=mxgraph.aws4.users;" vertex="1" parent="1">
    <mxGeometry x="30" y="200" width="48" height="48" as="geometry"/>
</mxCell>
```

### Auto Scaling Group / Security Group
```xml
<mxCell id="asg" value="Auto Scaling group" style="points=[[0,0],[0.25,0],[0.5,0],[0.75,0],[1,0],[1,0.25],[1,0.5],[1,0.75],[1,1],[0.75,1],[0.5,1],[0.25,1],[0,1],[0,0.75],[0,0.5],[0,0.25]];outlineConnect=0;gradientColor=none;html=1;whiteSpace=wrap;fontSize=12;fontStyle=0;container=1;pointerEvents=0;collapsible=0;recursiveResize=0;shape=mxgraph.aws4.groupCenter;grIcon=mxgraph.aws4.group_auto_scaling_group;grStroke=1;strokeColor=#D86613;fillColor=none;verticalAlign=top;align=center;fontColor=#D86613;dashed=1;spacingTop=25;" vertex="1" parent="priv-sub-a">
    <mxGeometry x="10" y="30" width="230" height="140" as="geometry"/>
</mxCell>

<mxCell id="sg" value="Security group" style="fillColor=none;strokeColor=#DD3522;verticalAlign=top;fontStyle=0;fontColor=#DD3522;whiteSpace=wrap;html=1;" vertex="1" parent="pub-sub-a">
    <mxGeometry x="10" y="30" width="230" height="80" as="geometry"/>
</mxCell>
```

---

## 矢印・コネクタ

### 基本スタイル
```xml
<!-- 通常の矢印 -->
<mxCell id="edge1" style="rounded=1;orthogonalLoop=1;jettySize=auto;html=1;endArrow=block;endFill=1;strokeWidth=1;edgeStyle=orthogonalEdgeStyle;" edge="1" parent="1" source="cloudfront" target="alb">
    <mxGeometry relative="1" as="geometry"/>
</mxCell>

<!-- ラベル付き矢印 -->
<mxCell id="edge2" value="HTTPS" style="rounded=1;orthogonalLoop=1;jettySize=auto;html=1;endArrow=block;endFill=1;strokeWidth=1;edgeStyle=orthogonalEdgeStyle;fontSize=10;" edge="1" parent="1" source="users" target="route53">
    <mxGeometry relative="1" as="geometry"/>
</mxCell>

<!-- 関連付け（破線） -->
<mxCell id="edge3" value="Protection" style="rounded=1;orthogonalLoop=1;jettySize=auto;html=1;endArrow=block;endFill=1;strokeWidth=1;edgeStyle=orthogonalEdgeStyle;dashed=1;strokeColor=#DD344C;fontSize=10;" edge="1" parent="1" source="waf" target="cloudfront">
    <mxGeometry relative="1" as="geometry"/>
</mxCell>
```

### 明示的ウェイポイントで経路を制御
```xml
<mxCell id="edge4" style="rounded=1;orthogonalLoop=1;jettySize=auto;html=1;endArrow=block;endFill=1;strokeWidth=1;edgeStyle=orthogonalEdgeStyle;" edge="1" parent="1" source="cloudfront" target="alb">
    <mxGeometry relative="1" as="geometry">
        <Array as="points">
            <mxPoint x="614" y="300"/>
            <mxPoint x="260" y="300"/>
        </Array>
    </mxGeometry>
</mxCell>
```

**重要ルール**:
- 矢印は完全に縦横方向のみ（斜め線は使用しない）
- 異なるコンテナ間のエッジは `parent="1"` を設定
- 矢印が図形やグループ枠と干渉しないよう迂回経路を設定

---

## レイアウト設計のコツ

- **スペース確保**: グループ間に最低50pxの余白
- **フロー方向**: 左→右 または 上→下 で統一
- **外部アイコン**: Users / Internet は AWS Cloud の左側に配置
- **Public Subnet**: 縦長にし、コンポーネントを縦方向に配置する余裕を持たせる
- **矢印の横断回避**: 矢印がRegion/VPC枠を不自然に横切る場合、アイコン配置を調整する

---

## マルチVPC・PrivateLink構成

2つのVPCを横並びに配置し、PrivateLinkで接続する例:

```xml
<!-- App VPC -->
<mxCell id="app-vpc" value="App VPC (10.0.0.0/16)" style="...shape=mxgraph.aws4.group;grIcon=mxgraph.aws4.group_vpc2;strokeColor=#8C4FFF;fillColor=none;..." vertex="1" parent="region">
    <mxGeometry x="20" y="130" width="550" height="600" as="geometry"/>
</mxCell>

<!-- TiDB VPC -->
<mxCell id="tidb-vpc" value="TiDB VPC (172.16.0.0/16)" style="...shape=mxgraph.aws4.group;grIcon=mxgraph.aws4.group_vpc2;strokeColor=#8C4FFF;fillColor=none;..." vertex="1" parent="region">
    <mxGeometry x="620" y="130" width="550" height="600" as="geometry"/>
</mxCell>

<!-- PrivateLink ラベル -->
<mxCell id="privatelink-label" value="AWS PrivateLink" style="rounded=1;whiteSpace=wrap;html=1;fillColor=#E1D5E7;strokeColor=#9673A6;fontStyle=1;fontSize=11;" vertex="1" parent="region">
    <mxGeometry x="530" y="400" width="120" height="30" as="geometry"/>
</mxCell>

<!-- VPC Endpoint → NLB (破線・紫) -->
<mxCell id="edge-privatelink" style="rounded=1;orthogonalLoop=1;jettySize=auto;html=1;endArrow=block;endFill=1;strokeWidth=1;edgeStyle=orthogonalEdgeStyle;dashed=1;strokeColor=#8C4FFF;" edge="1" parent="1" source="vpce" target="nlb">
    <mxGeometry relative="1" as="geometry"/>
</mxCell>
```

---

## 非AWSコンポーネントの表現

外部サービス（TiDB等）は角丸矩形で色分けして表現する:

```xml
<!-- TiDB Server (青) -->
<mxCell id="tidb-server" value="TiDB Server" style="rounded=1;whiteSpace=wrap;html=1;fillColor=#dae8fc;strokeColor=#6c8ebf;fontStyle=1;fontSize=11;" vertex="1" parent="tidb-priv-sub">
    <mxGeometry x="30" y="60" width="100" height="40" as="geometry"/>
</mxCell>

<!-- TiKV (緑) -->
<mxCell id="tikv" value="TiKV" style="rounded=1;whiteSpace=wrap;html=1;fillColor=#d5e8d4;strokeColor=#82b366;fontStyle=1;fontSize=11;" vertex="1" parent="tidb-priv-sub">
    <mxGeometry x="30" y="130" width="100" height="40" as="geometry"/>
</mxCell>

<!-- PD (黄) -->
<mxCell id="pd" value="PD" style="rounded=1;whiteSpace=wrap;html=1;fillColor=#fff2cc;strokeColor=#d6b656;fontStyle=1;fontSize=11;" vertex="1" parent="tidb-priv-sub">
    <mxGeometry x="160" y="60" width="100" height="40" as="geometry"/>
</mxCell>
```

---

## タイトル・説明・Architecture Notes

### タイトルと説明
```xml
<mxCell id="title" value="AWS Architecture: 3-Tier Web Application" style="text;html=1;strokeColor=none;fillColor=none;align=left;verticalAlign=middle;whiteSpace=wrap;rounded=0;fontSize=16;fontStyle=1" vertex="1" parent="1">
    <mxGeometry x="40" y="10" width="500" height="30" as="geometry"/>
</mxCell>
<mxCell id="subtitle" value="Multi-AZ VPC with CloudFront, ALB, EC2 Auto Scaling, and TiDB via PrivateLink" style="text;html=1;strokeColor=none;fillColor=none;align=left;verticalAlign=middle;whiteSpace=wrap;rounded=0;fontSize=12;" vertex="1" parent="1">
    <mxGeometry x="40" y="45" width="700" height="20" as="geometry"/>
</mxCell>
```

### Architecture Notes（図の下部）
```xml
<mxCell id="notes-box" value="" style="rounded=0;whiteSpace=wrap;html=1;fillColor=none;strokeColor=#666666;" vertex="1" parent="1">
    <mxGeometry x="40" y="1020" width="1200" height="140" as="geometry"/>
</mxCell>
<mxCell id="notes-title" value="Architecture Notes:" style="text;html=1;strokeColor=none;fillColor=none;align=left;verticalAlign=middle;whiteSpace=wrap;rounded=0;fontSize=14;fontStyle=1" vertex="1" parent="1">
    <mxGeometry x="50" y="1027" width="200" height="20" as="geometry"/>
</mxCell>
<mxCell id="notes-text" value="- CloudFront + WAF: エッジでのDDoS防御とIP制限&#xa;- ALB: パブリックサブネットに配置、EC2へのトラフィック分散&#xa;- EC2 Auto Scaling: プライベートサブネットでアプリケーション実行&#xa;- TiDB: 別VPCにPrivateLink経由で接続、分散SQLデータベース" style="text;html=1;strokeColor=none;fillColor=none;align=left;verticalAlign=top;whiteSpace=wrap;rounded=0;fontSize=11;" vertex="1" parent="1">
    <mxGeometry x="50" y="1052" width="1180" height="100" as="geometry"/>
</mxCell>
```

---

## チェックリスト

- [ ] すべてのAWSサービスがAWS Cloud枠内に配置されている
- [ ] グループの入れ子が正しい（AWS Cloud > Region > VPC > AZ > Subnet）
- [ ] 矢印がグループ境界を不自然に横切っていない
- [ ] エッジサービス（Route 53, CloudFront等）がVPC外の適切な位置に配置されている
- [ ] Internet Gateway がVPCの上端ボーダーに配置されている
- [ ] CloudFrontからのトラフィックが IGW を経由して ALB に到達している
- [ ] すべてのアイコンに適切なラベルがある
- [ ] Architecture Notes セクションが含まれている
- [ ] 異なるコンテナ間のエッジに `parent="1"` が設定されている
