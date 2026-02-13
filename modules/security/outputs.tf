output "kms_key_arn" {
  description = "ARN of the KMS key for encryption"
  value       = aws_kms_key.main.arn
}

output "kms_key_id" {
  description = "ID of the KMS key"
  value       = aws_kms_key.main.key_id
}

output "bedrock_agent_role_arn" {
  description = "ARN of the Bedrock Agent execution role"
  value       = aws_iam_role.bedrock_agent.arn
}

output "knowledge_base_role_arn" {
  description = "ARN of the Knowledge Base execution role"
  value       = aws_iam_role.knowledge_base.arn
}

output "lambda_slack_handler_role_arn" {
  description = "ARN of the Lambda Slack Handler execution role"
  value       = aws_iam_role.lambda_slack_handler.arn
}

output "lambda_message_processor_role_arn" {
  description = "ARN of the Lambda Message Processor execution role"
  value       = aws_iam_role.lambda_message_processor.arn
}

output "slack_secret_arn" {
  description = "ARN of the Slack secret in Secrets Manager"
  value       = aws_secretsmanager_secret.slack.arn
}
