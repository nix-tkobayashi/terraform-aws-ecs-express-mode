#------------------------------------------------------------------------------
# General
#------------------------------------------------------------------------------

variable "region" {
  description = "AWS Region to deploy resources"
  type        = string
  default     = "us-east-1"
}

variable "name_prefix" {
  description = "Prefix for resource names (e.g., 'myapp-dev')"
  type        = string
  default     = "ecs-express"
}

#------------------------------------------------------------------------------
# Network
#------------------------------------------------------------------------------

variable "vpc_cidr" {
  description = "CIDR block for VPC"
  type        = string
  default     = "10.0.0.0/16"
}

#------------------------------------------------------------------------------
# ECS Express Mode Service
#------------------------------------------------------------------------------

variable "service_name" {
  description = "ECS Express Mode Service Name (must be unique within the account/region)"
  type        = string
  default     = "ecs-express-service"
}

variable "container_image" {
  description = "Container image URI (e.g., 'jmalloc/echo-server:latest' for WebSocket testing)"
  type        = string
  default     = "jmalloc/echo-server:latest"
}

variable "container_port" {
  description = "Container port to expose"
  type        = number
  default     = 8080
}

variable "cpu" {
  description = "CPU units for the task (256, 512, 1024, 2048, 4096)"
  type        = number
  default     = 1024
}

variable "memory" {
  description = "Memory in MB for the task (512, 1024, 2048, 4096, 8192, etc.)"
  type        = number
  default     = 2048
}

variable "min_capacity" {
  description = "Minimum number of tasks for auto scaling"
  type        = number
  default     = 1
}

variable "max_capacity" {
  description = "Maximum number of tasks for auto scaling"
  type        = number
  default     = 10
}

variable "health_check_path" {
  description = "Health check path for the target group"
  type        = string
  default     = "/"
}
