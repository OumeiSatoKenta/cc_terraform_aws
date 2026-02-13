# -----------------------------------------------------------------------------
# S3 Bucket: Document Storage
# -----------------------------------------------------------------------------
resource "aws_s3_bucket" "knowledge_docs" {
  bucket = "${var.project_name}-knowledge-docs-${var.environment}"
  tags   = var.tags
}

resource "aws_s3_bucket_versioning" "knowledge_docs" {
  bucket = aws_s3_bucket.knowledge_docs.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "knowledge_docs" {
  bucket = aws_s3_bucket.knowledge_docs.id
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = var.kms_key_arn
    }
    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket_public_access_block" "knowledge_docs" {
  bucket = aws_s3_bucket.knowledge_docs.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# -----------------------------------------------------------------------------
# S3 Vectors: Vector Bucket + Index
# -----------------------------------------------------------------------------
resource "aws_s3vectors_vector_bucket" "main" {
  vector_bucket_name = "${var.project_name}-kb-vectors"

  encryption_configuration {
    sse_type    = "aws:kms"
    kms_key_arn = var.kms_key_arn
  }

  tags = var.tags
}

resource "aws_s3vectors_index" "main" {
  vector_bucket_name = aws_s3vectors_vector_bucket.main.vector_bucket_name
  index_name         = "knowledge-base-index"

  data_type       = "float32"
  dimension       = var.vector_dimension
  distance_metric = "cosine"

  metadata_configuration {
    non_filterable_metadata_keys = [
      "AMAZON_BEDROCK_TEXT",
      "AMAZON_BEDROCK_METADATA",
    ]
  }
}

# -----------------------------------------------------------------------------
# Bedrock Knowledge Base
# -----------------------------------------------------------------------------
resource "aws_bedrockagent_knowledge_base" "main" {
  name     = "${var.project_name}-kb"
  role_arn = var.kb_role_arn

  knowledge_base_configuration {
    type = "VECTOR"
    vector_knowledge_base_configuration {
      embedding_model_arn = "arn:aws:bedrock:${var.region}::foundation-model/amazon.titan-embed-text-v2:0"
      embedding_model_configuration {
        bedrock_embedding_model_configuration {
          dimensions = var.vector_dimension
        }
      }
    }
  }

  storage_configuration {
    type = "S3_VECTORS"
    s3_vectors_configuration {
      vector_bucket_arn = aws_s3vectors_vector_bucket.main.vector_bucket_arn
      index_name        = aws_s3vectors_index.main.index_name
    }
  }

  tags = var.tags
}

# -----------------------------------------------------------------------------
# Bedrock Data Source
# -----------------------------------------------------------------------------
resource "aws_bedrockagent_data_source" "s3" {
  knowledge_base_id = aws_bedrockagent_knowledge_base.main.id
  name              = "${var.project_name}-s3-datasource"

  data_source_configuration {
    type = "S3"
    s3_configuration {
      bucket_arn = aws_s3_bucket.knowledge_docs.arn
    }
  }
}
