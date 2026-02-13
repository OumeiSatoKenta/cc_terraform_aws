output "api_endpoint" {
  description = "Slack Events API endpoint URL"
  value       = module.slack_integration.api_endpoint
}

output "agent_id" {
  description = "Bedrock Agent ID"
  value       = module.bedrock_agent.agent_id
}

output "agent_alias_id" {
  description = "Bedrock Agent Alias ID"
  value       = module.bedrock_agent.agent_alias_id
}

output "knowledge_base_id" {
  description = "Bedrock Knowledge Base ID"
  value       = module.bedrock_knowledge_base.knowledge_base_id
}

output "docs_bucket_name" {
  description = "S3 bucket name for knowledge documents"
  value       = module.bedrock_knowledge_base.docs_bucket_name
}

output "slack_handler_function_name" {
  description = "Slack Handler Lambda function name"
  value       = module.slack_integration.slack_handler_function_name
}

output "message_processor_function_name" {
  description = "Message Processor Lambda function name"
  value       = module.slack_integration.message_processor_function_name
}
