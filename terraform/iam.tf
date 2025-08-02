# IAM Role for Lambda functions
resource "aws_iam_role" "lambda_execution_role" {
  name = "uw-workshop-lambda-execution-role-${local.region}"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Principal = {
          Service = "lambda.amazonaws.com"
        }
        Action = "sts:AssumeRole"
      }
    ]
  })

  managed_policy_arns = [
    "arn:aws:iam::aws:policy/service-role/AWSLambdaBasicExecutionRole",
    "arn:aws:iam::aws:policy/AmazonS3ReadOnlyAccess",
    "arn:aws:iam::aws:policy/AmazonBedrockFullAccess"
  ]

  tags = local.common_tags
}

# IAM Policies for Lambda Role
resource "aws_iam_role_policy" "bda_output_bucket_access" {
  name = "BDAOutputBucketFullAccess"
  role = aws_iam_role.lambda_execution_role.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = "s3:*"
        Resource = [
          aws_s3_bucket.bda_output_bucket.arn,
          "${aws_s3_bucket.bda_output_bucket.arn}/*"
        ]
      }
    ]
  })
}

resource "aws_iam_role_policy" "mock_output_bucket_access" {
  name = "MockOutputBucketFullAccess"
  role = aws_iam_role.lambda_execution_role.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = "s3:*"
        Resource = [
          aws_s3_bucket.mock_output_bucket.arn,
          "${aws_s3_bucket.mock_output_bucket.arn}/*"
        ]
      }
    ]
  })
}

resource "aws_iam_role_policy" "document_bucket_access" {
  name = "DocumentBucketFullAccess"
  role = aws_iam_role.lambda_execution_role.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = "s3:*"
        Resource = [
          aws_s3_bucket.document_bucket.arn,
          "${aws_s3_bucket.document_bucket.arn}/*"
        ]
      }
    ]
  })
}

resource "aws_iam_role_policy" "jobs_table_access" {
  name = "JobsTableAccess"
  role = aws_iam_role.lambda_execution_role.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "dynamodb:PutItem",
          "dynamodb:GetItem",
          "dynamodb:UpdateItem",
          "dynamodb:Query",
          "dynamodb:Scan"
        ]
        Resource = aws_dynamodb_table.jobs_table.arn
      }
    ]
  })
}

resource "aws_iam_role_policy" "sts_permissions" {
  name = "STSPermissions"
  role = aws_iam_role.lambda_execution_role.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect   = "Allow"
        Action   = "sts:GetCallerIdentity"
        Resource = "*"
      }
    ]
  })
}

resource "aws_iam_role_policy" "step_functions_permissions" {
  name = "StepFunctionsPermissions"
  role = aws_iam_role.lambda_execution_role.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "states:StartExecution",
          "states:DescribeExecution",
          "states:ListExecutions"
        ]
        Resource = "arn:aws:states:${local.region}:${local.account_id}:stateMachine:*"
      }
    ]
  })
}

# IAM Role for Step Functions
resource "aws_iam_role" "step_functions_execution_role" {
  name = "uw-workshop-step-functions-role-${local.region}"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Principal = {
          Service = "states.amazonaws.com"
        }
        Action = "sts:AssumeRole"
      }
    ]
  })

  managed_policy_arns = [
    "arn:aws:iam::aws:policy/service-role/AWSLambdaRole"
  ]

  tags = local.common_tags
}

# IAM Role for Frontend Deployment Lambda
resource "aws_iam_role" "frontend_deployment_lambda_role" {
  name = "uw-workshop-frontend-deployment-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Principal = {
          Service = "lambda.amazonaws.com"
        }
        Action = "sts:AssumeRole"
      }
    ]
  })

  managed_policy_arns = [
    "arn:aws:iam::aws:policy/service-role/AWSLambdaBasicExecutionRole"
  ]

  tags = local.common_tags
}

resource "aws_iam_role_policy" "frontend_deployment_policy" {
  name = "FrontendDeploymentPolicy"
  role = aws_iam_role.frontend_deployment_lambda_role.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "s3:PutObject",
          "s3:PutObjectAcl",
          "s3:DeleteObject",
          "s3:ListBucket"
        ]
        Resource = [
          aws_s3_bucket.frontend_bucket.arn,
          "${aws_s3_bucket.frontend_bucket.arn}/*"
        ]
      }
    ]
  })
}