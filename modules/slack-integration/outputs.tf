output "api_endpoint" {
  description = "API Gateway endpoint URL"
  value       = aws_apigatewayv2_api.main.api_endpoint
}

output "api_id" {
  description = "API Gateway ID"
  value       = aws_apigatewayv2_api.main.id
}

output "api_execution_arn" {
  description = "API Gateway execution ARN"
  value       = aws_apigatewayv2_api.main.execution_arn
}

output "api_stage_arn" {
  description = "API Gateway stage ARN"
  value       = aws_apigatewayv2_stage.main.arn
}

output "sqs_queue_arn" {
  description = "ARN of the SQS main queue"
  value       = aws_sqs_queue.main.arn
}

output "sqs_queue_url" {
  description = "URL of the SQS main queue"
  value       = aws_sqs_queue.main.url
}

output "sqs_dlq_arn" {
  description = "ARN of the SQS dead letter queue"
  value       = aws_sqs_queue.dlq.arn
}

output "slack_handler_function_name" {
  description = "Name of the Slack Handler Lambda function"
  value       = aws_lambda_function.slack_handler.function_name
}

output "slack_handler_arn" {
  description = "ARN of the Slack Handler Lambda function"
  value       = aws_lambda_function.slack_handler.arn
}

output "message_processor_function_name" {
  description = "Name of the Message Processor Lambda function"
  value       = aws_lambda_function.message_processor.function_name
}

output "message_processor_arn" {
  description = "ARN of the Message Processor Lambda function"
  value       = aws_lambda_function.message_processor.arn
}
