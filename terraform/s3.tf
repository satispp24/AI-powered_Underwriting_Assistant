# S3 Bucket for document ingestion
resource "aws_s3_bucket" "document_bucket" {
  bucket        = "uw-workshop-${local.account_id}-landing"
  force_destroy = true
  tags          = local.common_tags
}

resource "aws_s3_bucket_versioning" "document_bucket" {
  bucket = aws_s3_bucket.document_bucket.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_public_access_block" "document_bucket" {
  bucket = aws_s3_bucket.document_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_notification" "document_bucket" {
  bucket      = aws_s3_bucket.document_bucket.id
  eventbridge = true
}

resource "aws_s3_bucket_cors_configuration" "document_bucket" {
  bucket = aws_s3_bucket.document_bucket.id

  cors_rule {
    allowed_headers = ["*"]
    allowed_methods = ["GET", "PUT", "POST", "DELETE", "HEAD"]
    allowed_origins = ["https://${aws_cloudfront_distribution.frontend.domain_name}"]
    max_age_seconds = 3000
  }
}

# S3 Bucket for BDA output
resource "aws_s3_bucket" "bda_output_bucket" {
  bucket        = "uw-workshop-${local.account_id}-bda-output"
  force_destroy = true
  tags          = local.common_tags
}

resource "aws_s3_bucket_versioning" "bda_output_bucket" {
  bucket = aws_s3_bucket.bda_output_bucket.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_public_access_block" "bda_output_bucket" {
  bucket = aws_s3_bucket.bda_output_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# S3 Bucket for Mock Output
resource "aws_s3_bucket" "mock_output_bucket" {
  bucket        = "uw-workshop-${local.account_id}-mock-output"
  force_destroy = true
  tags          = local.common_tags
}

resource "aws_s3_bucket_versioning" "mock_output_bucket" {
  bucket = aws_s3_bucket.mock_output_bucket.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_public_access_block" "mock_output_bucket" {
  bucket = aws_s3_bucket.mock_output_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# S3 Bucket for React Frontend Hosting
resource "aws_s3_bucket" "frontend_bucket" {
  bucket        = "uw-workshop-${local.account_id}-frontend"
  force_destroy = true
  tags          = local.common_tags
}

resource "aws_s3_bucket_public_access_block" "frontend_bucket" {
  bucket = aws_s3_bucket.frontend_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# S3 Bucket Policy for Frontend
resource "aws_s3_bucket_policy" "frontend_bucket" {
  bucket = aws_s3_bucket.frontend_bucket.id

  policy = jsonencode({
    Statement = [
      {
        Sid    = "AllowCloudFrontServicePrincipalReadOnly"
        Effect = "Allow"
        Principal = {
          Service = "cloudfront.amazonaws.com"
        }
        Action   = "s3:GetObject"
        Resource = "${aws_s3_bucket.frontend_bucket.arn}/*"
        Condition = {
          StringEquals = {
            "AWS:SourceArn" = aws_cloudfront_distribution.frontend.arn
          }
        }
      }
    ]
  })
}