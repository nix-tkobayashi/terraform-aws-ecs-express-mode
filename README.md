# ECS Express Mode Terraform

AWS ECS Express Mode を簡単にデプロイするための Terraform コードです。

## 構成

- **main.tf**: メインのTerraformリソース定義
- **variables.tf**: 変数定義

## 作成されるリソース

1. **VPCとネットワーク**
   - VPC
   - パブリックサブネット（最大3つのAZ）
   - インターネットゲートウェイ
   - ルートテーブル

2. **IAMロール**
   - Task Execution Role
   - Infrastructure Role

3. **ECS Express Modeサービス**
   - FargateベースのECSサービス
   - Application Load Balancer（自動作成）
   - オートスケーリング設定

## 使用方法

### 1. 事前準備

AWS認証情報を設定：

```bash
export AWS_ACCESS_KEY_ID="your-access-key"
export AWS_SECRET_ACCESS_KEY="your-secret-key"
export AWS_SESSION_TOKEN="your-session-token"  # 必要な場合
```

### 2. 変数のカスタマイズ（任意）

`terraform.tfvars` ファイルを作成して変数を上書き：

```hcl
region          = "ap-northeast-1"
name_prefix     = "myapp-prod"
service_name    = "myapp-service"
container_image = "nginx:latest"
container_port  = 80
```

### 3. デプロイ

```bash
terraform init
terraform plan
terraform apply
```

### 4. 出力値の確認

デプロイ後、以下の出力値が表示されます：

- `express_service_endpoint`: サービスのエンドポイントURL
- `express_service_domain`: サービスのドメイン名
- `websocket_test_url`: WebSocketテストURL（echo-server使用時）

## 変数一覧

| 変数名 | 説明 | デフォルト値 |
|--------|------|--------------|
| `region` | AWSリージョン | `us-east-1` |
| `name_prefix` | リソース名のプレフィックス | `ecs-express` |
| `vpc_cidr` | VPCのCIDRブロック | `10.0.0.0/16` |
| `service_name` | ECSサービス名 | `ecs-express-service` |
| `container_image` | コンテナイメージ | `jmalloc/echo-server:latest` |
| `container_port` | コンテナポート | `8080` |
| `cpu` | CPU単位 | `1024` |
| `memory` | メモリ(MB) | `2048` |
| `min_capacity` | 最小タスク数 | `1` |
| `max_capacity` | 最大タスク数 | `10` |
| `health_check_path` | ヘルスチェックパス | `/` |

## クリーンアップ

```bash
terraform destroy
```

## 注意事項

- **Terraform AWS Provider 6.0以上**が必要です
- ECS Express Mode は一部リージョンでのみ利用可能です
- 料金: Fargate、ALB、CloudWatch Logs、データ転送の費用が発生します

## 参考資料

- [Amazon ECS Express Mode Documentation](https://docs.aws.amazon.com/AmazonECS/latest/developerguide/express-service-overview.html)
- [Terraform AWS Provider - ECS Express Gateway Service](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/ecs_express_gateway_service)
