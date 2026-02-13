variable "project_name" {
  description = "Project name used as prefix for all resources"
  type        = string
}

variable "environment" {
  description = "Deployment environment (dev, staging, prod)"
  type        = string
}

variable "agent_role_arn" {
  description = "IAM role ARN for Bedrock Agent execution"
  type        = string
}

variable "foundation_model_id" {
  description = "Foundation model ID or inference profile ID for Bedrock Agent"
  type        = string
  default     = "us.anthropic.claude-sonnet-4-5-20250929-v1:0"
}

variable "kms_key_arn" {
  description = "KMS key ARN for encryption"
  type        = string
}

variable "knowledge_base_id" {
  description = "ID of the Bedrock Knowledge Base to associate"
  type        = string
}

variable "idle_session_ttl_seconds" {
  description = "Idle session TTL in seconds for Bedrock Agent"
  type        = number
  default     = 1800
}

variable "tags" {
  description = "Common tags for all resources"
  type        = map(string)
  default     = {}
}
