# -----------------------------------------------------------------------------
# SQS Queue + DLQ
# -----------------------------------------------------------------------------
resource "aws_sqs_queue" "dlq" {
  name                      = "${var.project_name}-dlq"
  message_retention_seconds = 1209600 # 14 days
  kms_master_key_id         = var.kms_key_arn

  tags = var.tags
}

resource "aws_sqs_queue" "main" {
  name                       = "${var.project_name}-queue"
  visibility_timeout_seconds = 720    # 6x Lambda timeout (120s)
  message_retention_seconds  = 345600 # 4 days
  kms_master_key_id          = var.kms_key_arn

  redrive_policy = jsonencode({
    deadLetterTargetArn = aws_sqs_queue.dlq.arn
    maxReceiveCount     = 3
  })

  tags = var.tags
}

# -----------------------------------------------------------------------------
# DynamoDB: Idempotency Store
# -----------------------------------------------------------------------------
resource "aws_dynamodb_table" "idempotency" {
  name         = "${var.project_name}-idempotency"
  billing_mode = "PAY_PER_REQUEST"
  hash_key     = "id"

  attribute {
    name = "id"
    type = "S"
  }

  ttl {
    attribute_name = "expiration"
    enabled        = true
  }

  server_side_encryption {
    enabled     = true
    kms_key_arn = var.kms_key_arn
  }

  point_in_time_recovery {
    enabled = true
  }

  tags = var.tags
}

# -----------------------------------------------------------------------------
# API Gateway HTTP API
# -----------------------------------------------------------------------------
resource "aws_apigatewayv2_api" "main" {
  name          = "${var.project_name}-api-${var.environment}"
  protocol_type = "HTTP"

  tags = var.tags
}

resource "aws_apigatewayv2_stage" "main" {
  api_id      = aws_apigatewayv2_api.main.id
  name        = "$default"
  auto_deploy = true

  tags = var.tags
}

resource "aws_apigatewayv2_integration" "slack_handler" {
  api_id                 = aws_apigatewayv2_api.main.id
  integration_type       = "AWS_PROXY"
  integration_uri        = aws_lambda_function.slack_handler.invoke_arn
  payload_format_version = "2.0"
}

resource "aws_apigatewayv2_route" "slack_events" {
  api_id    = aws_apigatewayv2_api.main.id
  route_key = "POST /slack/events"
  target    = "integrations/${aws_apigatewayv2_integration.slack_handler.id}"
}

# -----------------------------------------------------------------------------
# Lambda: Slack Handler
# -----------------------------------------------------------------------------
data "archive_file" "slack_handler" {
  type        = "zip"
  source_dir  = "${path.root}/lambda/slack_handler"
  output_path = "${path.root}/build/slack_handler.zip"
}

resource "aws_lambda_function" "slack_handler" {
  function_name    = "${var.project_name}-slack-handler"
  handler          = "index.handler"
  runtime          = "python3.12"
  timeout          = 10
  memory_size      = 256
  filename         = data.archive_file.slack_handler.output_path
  source_code_hash = data.archive_file.slack_handler.output_base64sha256
  role             = var.slack_handler_role_arn

  environment {
    variables = {
      QUEUE_URL              = aws_sqs_queue.main.url
      SLACK_SECRET_ARN       = var.slack_secret_arn
      IDEMPOTENCY_TABLE_NAME = aws_dynamodb_table.idempotency.name
    }
  }

  tags = var.tags
}

resource "aws_lambda_permission" "api_gateway" {
  statement_id  = "AllowAPIGatewayInvoke"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.slack_handler.function_name
  principal     = "apigateway.amazonaws.com"
  source_arn    = "${aws_apigatewayv2_api.main.execution_arn}/*/*"
}

# -----------------------------------------------------------------------------
# Lambda: Message Processor
# -----------------------------------------------------------------------------
data "archive_file" "message_processor" {
  type        = "zip"
  source_dir  = "${path.root}/lambda/message_processor"
  output_path = "${path.root}/build/message_processor.zip"
}

resource "aws_lambda_function" "message_processor" {
  function_name    = "${var.project_name}-message-processor"
  handler          = "index.handler"
  runtime          = "python3.12"
  timeout          = 120
  memory_size      = 512
  filename         = data.archive_file.message_processor.output_path
  source_code_hash = data.archive_file.message_processor.output_base64sha256
  role             = var.processor_role_arn

  environment {
    variables = {
      BEDROCK_AGENT_ID       = var.agent_id
      BEDROCK_AGENT_ALIAS_ID = var.agent_alias_id
      SLACK_SECRET_ARN       = var.slack_secret_arn
    }
  }

  tags = var.tags
}

# -----------------------------------------------------------------------------
# Lambda Event Source Mapping: SQS → Message Processor
# -----------------------------------------------------------------------------
resource "aws_lambda_event_source_mapping" "sqs_to_processor" {
  event_source_arn                   = aws_sqs_queue.main.arn
  function_name                      = aws_lambda_function.message_processor.arn
  batch_size                         = 10
  maximum_batching_window_in_seconds = 5

  function_response_types = ["ReportBatchItemFailures"]
}

# -----------------------------------------------------------------------------
# CloudWatch Log Groups
# -----------------------------------------------------------------------------
resource "aws_cloudwatch_log_group" "slack_handler" {
  name              = "/aws/lambda/${var.project_name}-slack-handler"
  retention_in_days = 30
  kms_key_id        = var.kms_key_arn

  tags = var.tags
}

resource "aws_cloudwatch_log_group" "message_processor" {
  name              = "/aws/lambda/${var.project_name}-message-processor"
  retention_in_days = 30
  kms_key_id        = var.kms_key_arn

  tags = var.tags
}
