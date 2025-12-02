terraform {
  required_version = ">= 1.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }
}

provider "aws" {
  region = var.region
}

# データソース: 利用可能なAZを取得
data "aws_availability_zones" "available" {
  state = "available"
}

# 現在のリージョン情報を取得
data "aws_region" "current" {}

# VPC
resource "aws_vpc" "main" {
  cidr_block           = var.vpc_cidr
  enable_dns_hostnames = true
  enable_dns_support   = true

  tags = {
    Name = "${var.name_prefix}-vpc"
  }
}

# インターネットゲートウェイ
resource "aws_internet_gateway" "main" {
  vpc_id = aws_vpc.main.id

  tags = {
    Name = "${var.name_prefix}-igw"
  }
}

# パブリックサブネット（AZ1）
resource "aws_subnet" "public_1" {
  vpc_id                  = aws_vpc.main.id
  cidr_block              = cidrsubnet(var.vpc_cidr, 8, 1)
  availability_zone       = data.aws_availability_zones.available.names[0]
  map_public_ip_on_launch = true

  tags = {
    Name = "${var.name_prefix}-public-subnet-1"
    Type = "public"
  }
}

# パブリックサブネット（AZ2）
resource "aws_subnet" "public_2" {
  vpc_id                  = aws_vpc.main.id
  cidr_block              = cidrsubnet(var.vpc_cidr, 8, 2)
  availability_zone       = data.aws_availability_zones.available.names[1]
  map_public_ip_on_launch = true

  tags = {
    Name = "${var.name_prefix}-public-subnet-2"
    Type = "public"
  }
}

# パブリックサブネット（AZ3）- 3つのAZを推奨
resource "aws_subnet" "public_3" {
  count                   = length(data.aws_availability_zones.available.names) >= 3 ? 1 : 0
  vpc_id                  = aws_vpc.main.id
  cidr_block              = cidrsubnet(var.vpc_cidr, 8, 3)
  availability_zone       = data.aws_availability_zones.available.names[2]
  map_public_ip_on_launch = true

  tags = {
    Name = "${var.name_prefix}-public-subnet-3"
    Type = "public"
  }
}

# パブリックルートテーブル
resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.main.id
  }

  tags = {
    Name = "${var.name_prefix}-public-rt"
  }
}

# パブリックサブネットとルートテーブルの関連付け
resource "aws_route_table_association" "public_1" {
  subnet_id      = aws_subnet.public_1.id
  route_table_id = aws_route_table.public.id
}

resource "aws_route_table_association" "public_2" {
  subnet_id      = aws_subnet.public_2.id
  route_table_id = aws_route_table.public.id
}

resource "aws_route_table_association" "public_3" {
  count          = length(aws_subnet.public_3) > 0 ? 1 : 0
  subnet_id      = aws_subnet.public_3[0].id
  route_table_id = aws_route_table.public.id
}

# Task Execution Role
resource "aws_iam_role" "ecs_task_execution_role" {
  name = "${var.name_prefix}-task-execution-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Principal = {
          Service = "ecs-tasks.amazonaws.com"
        }
        Action = "sts:AssumeRole"
      }
    ]
  })

  tags = {
    Name = "${var.name_prefix}-task-execution-role"
  }
}

# Task Execution Role にマネージドポリシーをアタッチ
resource "aws_iam_role_policy_attachment" "ecs_task_execution_role_policy" {
  role       = aws_iam_role.ecs_task_execution_role.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AmazonECSTaskExecutionRolePolicy"
}

# Infrastructure Role
resource "aws_iam_role" "ecs_infrastructure_role" {
  name = "${var.name_prefix}-infrastructure-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "AllowAccessInfrastructureForECSExpressServices"
        Effect = "Allow"
        Principal = {
          Service = "ecs.amazonaws.com"
        }
        Action = "sts:AssumeRole"
      }
    ]
  })

  tags = {
    Name = "${var.name_prefix}-infrastructure-role"
  }
}

# Infrastructure Role にマネージドポリシーをアタッチ
resource "aws_iam_role_policy_attachment" "ecs_infrastructure_role_policy" {
  role       = aws_iam_role.ecs_infrastructure_role.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AmazonECSInfrastructureRoleforExpressGatewayServices"
}

# ECS Express Mode サービス
resource "aws_ecs_express_gateway_service" "main" {
  service_name = var.service_name

  primary_container {
    image          = var.container_image
    container_port = var.container_port
  }

  execution_role_arn      = aws_iam_role.ecs_task_execution_role.arn
  infrastructure_role_arn = aws_iam_role.ecs_infrastructure_role.arn

  # ネットワーク設定
  # security_groupsを省略すると、ECS Express Modeが自動的にセキュリティグループを作成・管理する
  network_configuration {
    subnets = toset(concat(
      [aws_subnet.public_1.id, aws_subnet.public_2.id],
      length(aws_subnet.public_3) > 0 ? [aws_subnet.public_3[0].id] : []
    ))
  }

  # ECS Express Modeによって管理されるリソースの変更を無視
  lifecycle {
    ignore_changes = [
      network_configuration[0].security_groups
    ]
  }

  # CPU/メモリ設定
  cpu    = tostring(var.cpu)
  memory = tostring(var.memory)

  # スケーリング設定
  scaling_target {
    min_task_count            = var.min_capacity
    max_task_count            = var.max_capacity
    auto_scaling_metric       = "AVERAGE_CPU"
    auto_scaling_target_value = 60
  }

  # ヘルスチェックパス
  health_check_path = var.health_check_path

  tags = {
    Name = var.service_name
  }
}

# ECS Express Modeが提供するドメイン名を取得
locals {
  # ingress_paths[0].endpoint はドメイン名を含む（プロトコル有無は状態により異なる）
  express_service_endpoint_raw = aws_ecs_express_gateway_service.main.ingress_paths[0].endpoint
  # "https://" を除去してドメイン名のみを取得（ない場合はそのまま）
  express_service_domain = replace(local.express_service_endpoint_raw, "https://", "")
  # 完全なURLを生成
  express_service_endpoint = "https://${local.express_service_domain}"
}

#------------------------------------------------------------------------------
# Outputs
#------------------------------------------------------------------------------

output "vpc_id" {
  description = "VPC ID"
  value       = aws_vpc.main.id
}

output "public_subnet_ids" {
  description = "Public Subnet IDs"
  value = concat(
    [aws_subnet.public_1.id, aws_subnet.public_2.id],
    length(aws_subnet.public_3) > 0 ? [aws_subnet.public_3[0].id] : []
  )
}

output "ecs_service_arn" {
  description = "ECS Express Mode Service ARN"
  value       = aws_ecs_express_gateway_service.main.service_arn
}

output "ecs_service_name" {
  description = "ECS Express Mode Service Name"
  value       = aws_ecs_express_gateway_service.main.service_name
}

output "express_service_endpoint" {
  description = "ECS Express Mode Service Endpoint URL (HTTPS)"
  value       = local.express_service_endpoint
}

output "express_service_domain" {
  description = "ECS Express Mode Service Domain Name"
  value       = local.express_service_domain
}

output "websocket_test_url" {
  description = "WebSocket Test UI URL (if using jmalloc/echo-server)"
  value       = "${local.express_service_endpoint}/.ws"
}
