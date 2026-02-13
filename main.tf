# -----------------------------------------------------------------------------
# Security Module (Foundation - no dependencies)
# -----------------------------------------------------------------------------
module "security" {
  source = "./modules/security"

  project_name = var.project_name
  environment  = var.environment
  region       = var.region
  tags         = local.common_tags
}

# -----------------------------------------------------------------------------
# Bedrock Knowledge Base Module (depends on: security)
# -----------------------------------------------------------------------------
module "bedrock_knowledge_base" {
  source = "./modules/bedrock-knowledge-base"

  project_name = var.project_name
  environment  = var.environment
  region       = var.region
  kms_key_arn  = module.security.kms_key_arn
  kb_role_arn  = module.security.knowledge_base_role_arn
  tags         = local.common_tags
}

# -----------------------------------------------------------------------------
# Bedrock Agent Module (depends on: security, bedrock-knowledge-base)
# -----------------------------------------------------------------------------
module "bedrock_agent" {
  source = "./modules/bedrock-agent"

  project_name      = var.project_name
  environment       = var.environment
  agent_role_arn    = module.security.bedrock_agent_role_arn
  kms_key_arn       = module.security.kms_key_arn
  knowledge_base_id = module.bedrock_knowledge_base.knowledge_base_id
  tags              = local.common_tags
}

# -----------------------------------------------------------------------------
# Slack Integration Module (depends on: security, bedrock-agent)
# -----------------------------------------------------------------------------
module "slack_integration" {
  source = "./modules/slack-integration"

  project_name           = var.project_name
  environment            = var.environment
  region                 = var.region
  kms_key_arn            = module.security.kms_key_arn
  slack_handler_role_arn = module.security.lambda_slack_handler_role_arn
  processor_role_arn     = module.security.lambda_message_processor_role_arn
  slack_secret_arn       = module.security.slack_secret_arn
  agent_id               = module.bedrock_agent.agent_id
  agent_alias_id         = module.bedrock_agent.agent_alias_id
  tags                   = local.common_tags
}
