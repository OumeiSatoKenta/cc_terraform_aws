variable "project_name" {
  description = "Project name used as prefix for all resources"
  type        = string
}

variable "environment" {
  description = "Deployment environment (dev, staging, prod)"
  type        = string
}

variable "region" {
  description = "AWS region"
  type        = string
}

variable "kms_key_arn" {
  description = "KMS key ARN for encryption"
  type        = string
}

variable "slack_handler_role_arn" {
  description = "IAM role ARN for Slack Handler Lambda"
  type        = string
}

variable "processor_role_arn" {
  description = "IAM role ARN for Message Processor Lambda"
  type        = string
}

variable "slack_secret_arn" {
  description = "ARN of the Slack secret in Secrets Manager"
  type        = string
}

variable "agent_id" {
  description = "Bedrock Agent ID"
  type        = string
}

variable "agent_alias_id" {
  description = "Bedrock Agent Alias ID"
  type        = string
}

variable "tags" {
  description = "Common tags for all resources"
  type        = map(string)
  default     = {}
}
