# -----------------------------------------------------------------------------
# Bedrock Agent
# -----------------------------------------------------------------------------
resource "aws_bedrockagent_agent" "main" {
  agent_name                  = "${var.project_name}-agent-${var.environment}"
  agent_resource_role_arn     = var.agent_role_arn
  foundation_model            = var.foundation_model_id
  customer_encryption_key_arn = var.kms_key_arn
  idle_session_ttl_in_seconds = var.idle_session_ttl_seconds

  instruction = file("${path.module}/instruction.txt")

  tags = var.tags
}

# -----------------------------------------------------------------------------
# Agent Alias
# -----------------------------------------------------------------------------
resource "aws_bedrockagent_agent_alias" "main" {
  agent_alias_name = "${var.project_name}-alias-${var.environment}"
  agent_id         = aws_bedrockagent_agent.main.agent_id

  tags = var.tags
}

# -----------------------------------------------------------------------------
# Agent - Knowledge Base Association
# -----------------------------------------------------------------------------
resource "aws_bedrockagent_agent_knowledge_base_association" "main" {
  agent_id             = aws_bedrockagent_agent.main.agent_id
  knowledge_base_id    = var.knowledge_base_id
  description          = "Knowledge base for RAG search"
  knowledge_base_state = "ENABLED"
}
