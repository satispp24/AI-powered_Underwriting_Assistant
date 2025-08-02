# Frontend Outputs
output "cloudfront_url" {
  description = "URL of the CloudFront distribution for the React frontend"
  value       = "https://${aws_cloudfront_distribution.frontend.domain_name}"
}

output "frontend_bucket_name" {
  description = "Name of the S3 bucket for frontend hosting"
  value       = aws_s3_bucket.frontend_bucket.id
}

output "api_gateway_url" {
  description = "URL of the API Gateway for backend communication"
  value       = "https://${aws_api_gateway_rest_api.underwriting_api.id}.execute-api.${local.region}.amazonaws.com/prod"
}

# Existing Outputs
output "document_bucket_name" {
  description = "Name of the S3 bucket for document ingestion"
  value       = aws_s3_bucket.document_bucket.id
}

output "bda_output_bucket_name" {
  description = "Name of the S3 bucket for BDA output"
  value       = aws_s3_bucket.bda_output_bucket.id
}

output "mock_output_bucket_name" {
  description = "Name of the S3 bucket for mock output"
  value       = aws_s3_bucket.mock_output_bucket.id
}

output "jobs_table_name" {
  description = "Name of the DynamoDB table for jobs"
  value       = aws_dynamodb_table.jobs_table.name
}