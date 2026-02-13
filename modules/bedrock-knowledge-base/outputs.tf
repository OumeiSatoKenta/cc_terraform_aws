output "knowledge_base_id" {
  description = "ID of the Bedrock Knowledge Base"
  value       = aws_bedrockagent_knowledge_base.main.id
}

output "knowledge_base_arn" {
  description = "ARN of the Bedrock Knowledge Base"
  value       = aws_bedrockagent_knowledge_base.main.arn
}

output "data_source_id" {
  description = "ID of the Bedrock Data Source"
  value       = aws_bedrockagent_data_source.s3.data_source_id
}

output "docs_bucket_name" {
  description = "Name of the S3 bucket for knowledge documents"
  value       = aws_s3_bucket.knowledge_docs.id
}

output "docs_bucket_arn" {
  description = "ARN of the S3 bucket for knowledge documents"
  value       = aws_s3_bucket.knowledge_docs.arn
}

output "vector_bucket_arn" {
  description = "ARN of the S3 Vectors vector bucket"
  value       = aws_s3vectors_vector_bucket.main.vector_bucket_arn
}
