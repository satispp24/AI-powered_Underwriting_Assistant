# DynamoDB Table for Jobs
resource "aws_dynamodb_table" "jobs_table" {
  name           = "ai-underwriting-jobs-${var.stack_name}"
  billing_mode   = "PAY_PER_REQUEST"
  hash_key       = "jobId"

  attribute {
    name = "jobId"
    type = "S"
  }

  tags = merge(local.common_tags, {
    Project = "AIUnderwritingAssistant"
  })
}