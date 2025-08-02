# Lambda Layers
resource "aws_lambda_layer_version" "pdf_processing_layer" {
  layer_name          = "pdf-processing-layer"
  description         = "Layer containing pdf2image and its dependencies"
  filename            = "../assets/pdf-tools-py312.zip"
  compatible_runtimes = ["python3.12"]
  compatible_architectures = ["x86_64"]
}

resource "aws_lambda_layer_version" "boto3_layer" {
  layer_name          = "boto3-lambda-layer"
  description         = "Layer containing Boto3 and its dependencies"
  filename            = "../assets/boto3_lambda_layer.zip"
  compatible_runtimes = ["python3.12"]
  compatible_architectures = ["x86_64"]
}

resource "aws_lambda_layer_version" "strands_sdk_layer" {
  layer_name          = "strands-sdk-layer"
  description         = "Layer containing the Strands Agents SDK and its essential dependencies"
  filename            = "../assets/strands-sdk-py312.zip"
  compatible_runtimes = ["python3.12"]
  compatible_architectures = ["x86_64"]
}

resource "aws_lambda_layer_version" "frontend_bundle_layer" {
  layer_name          = "frontend-bundle-layer"
  description         = "Layer containing the built React frontend files"
  filename            = "../assets/frontend.zip"
  compatible_runtimes = ["python3.12"]
}

# Lambda Functions
resource "aws_lambda_function" "api_handler" {
  function_name = "uw-workshop-api-handler-lambda"
  runtime       = "python3.12"
  handler       = "index.lambda_handler"
  role          = aws_iam_role.lambda_execution_role.arn
  timeout       = 30
  memory_size   = 256

  layers = [aws_lambda_layer_version.boto3_layer.arn]

  environment {
    variables = {
      DOCUMENT_BUCKET    = aws_s3_bucket.document_bucket.id
      STATE_MACHINE_ARN  = aws_sfn_state_machine.underwriting_workflow.arn
      JOBS_TABLE_NAME    = aws_dynamodb_table.jobs_table.name
    }
  }

  filename         = "api_handler.zip"
  source_code_hash = data.archive_file.api_handler.output_base64sha256

  tags = local.common_tags
}

resource "aws_lambda_function" "classify" {
  function_name = "classify-lambda"
  runtime       = "python3.12"
  handler       = "index.lambda_handler"
  role          = aws_iam_role.lambda_execution_role.arn
  timeout       = 300
  memory_size   = 256

  layers = [
    aws_lambda_layer_version.pdf_processing_layer.arn,
    aws_lambda_layer_version.boto3_layer.arn
  ]

  environment {
    variables = {
      JOBS_TABLE_NAME    = aws_dynamodb_table.jobs_table.name
      BEDROCK_MODEL_ID   = "us.anthropic.claude-3-5-sonnet-20241022-v2:0"
    }
  }

  filename         = "classify.zip"
  source_code_hash = data.archive_file.classify.output_base64sha256

  tags = local.common_tags
}

resource "aws_lambda_function" "bedrock_extract" {
  function_name = "bedrock-extract-lambda"
  runtime       = "python3.12"
  handler       = "index.lambda_handler"
  role          = aws_iam_role.lambda_execution_role.arn
  timeout       = 300
  memory_size   = 256

  layers = [
    aws_lambda_layer_version.pdf_processing_layer.arn,
    aws_lambda_layer_version.boto3_layer.arn
  ]

  environment {
    variables = {
      BEDROCK_MODEL_ID           = "us.anthropic.claude-3-5-sonnet-20241022-v2:0"
      MAX_PAGES_FOR_EXTRACTION   = "10"
      JOBS_TABLE_NAME           = aws_dynamodb_table.jobs_table.name
    }
  }

  filename         = "bedrock_extract.zip"
  source_code_hash = data.archive_file.bedrock_extract.output_base64sha256

  tags = local.common_tags
}

resource "aws_lambda_function" "bda_extract" {
  function_name = "bda-extract-lambda"
  runtime       = "python3.12"
  handler       = "index.lambda_handler"
  role          = aws_iam_role.lambda_execution_role.arn
  timeout       = 900
  memory_size   = 256

  layers = [
    aws_lambda_layer_version.pdf_processing_layer.arn,
    aws_lambda_layer_version.boto3_layer.arn
  ]

  environment {
    variables = {
      TARGET_BUCKET_NAME    = aws_s3_bucket.bda_output_bucket.id
      POLL_INTERVAL_SECONDS = "15"
      MAX_POLL_ATTEMPTS     = "40"
      JOBS_TABLE_NAME       = aws_dynamodb_table.jobs_table.name
      BDA_PROJECT_ARN       = "UPDATE_WITH_YOUR_BDA_PROJECT_ARN"
    }
  }

  filename         = "bda_extract.zip"
  source_code_hash = data.archive_file.bda_extract.output_base64sha256

  tags = local.common_tags
}

resource "aws_lambda_function" "analyze" {
  function_name = "analyze-lambda"
  runtime       = "python3.12"
  handler       = "index.lambda_handler"
  role          = aws_iam_role.lambda_execution_role.arn
  timeout       = 300
  memory_size   = 256

  layers = [aws_lambda_layer_version.boto3_layer.arn]

  environment {
    variables = {
      BEDROCK_ANALYSIS_MODEL_ID = "us.anthropic.claude-3-5-sonnet-20241022-v2:0"
      JOBS_TABLE_NAME          = aws_dynamodb_table.jobs_table.name
    }
  }

  filename         = "analyze.zip"
  source_code_hash = data.archive_file.analyze.output_base64sha256

  tags = local.common_tags
}

resource "aws_lambda_function" "act" {
  function_name = "act-lambda"
  runtime       = "python3.12"
  handler       = "index.lambda_handler"
  role          = aws_iam_role.lambda_execution_role.arn
  timeout       = 300
  memory_size   = 256

  layers = [
    aws_lambda_layer_version.strands_sdk_layer.arn,
    aws_lambda_layer_version.boto3_layer.arn
  ]

  environment {
    variables = {
      MOCK_OUTPUT_S3_BUCKET = aws_s3_bucket.mock_output_bucket.id
      JOBS_TABLE_NAME       = aws_dynamodb_table.jobs_table.name
    }
  }

  filename         = "act.zip"
  source_code_hash = data.archive_file.act.output_base64sha256

  tags = local.common_tags
}

resource "aws_lambda_function" "chat" {
  function_name = "ai-underwriting-chat-lambda"
  runtime       = "python3.12"
  handler       = "index.lambda_handler"
  role          = aws_iam_role.lambda_execution_role.arn
  timeout       = 60
  memory_size   = 256

  layers = [aws_lambda_layer_version.boto3_layer.arn]

  environment {
    variables = {
      JOBS_TABLE_NAME       = aws_dynamodb_table.jobs_table.name
      BEDROCK_CHAT_MODEL_ID = "us.anthropic.claude-3-5-sonnet-20241022-v2:0"
    }
  }

  filename         = "chat.zip"
  source_code_hash = data.archive_file.chat.output_base64sha256

  tags = local.common_tags
}

resource "aws_lambda_function" "frontend_deployment" {
  function_name = "uw-workshop-frontend-deployment-${var.stack_name}"
  runtime       = "python3.12"
  handler       = "index.lambda_handler"
  role          = aws_iam_role.frontend_deployment_lambda_role.arn
  timeout       = 300
  memory_size   = 512

  layers = [aws_lambda_layer_version.frontend_bundle_layer.arn]

  environment {
    variables = {
      FRONTEND_LAYER_ARN = aws_lambda_layer_version.frontend_bundle_layer.arn
    }
  }

  filename         = "frontend_deployment.zip"
  source_code_hash = data.archive_file.frontend_deployment.output_base64sha256

  tags = local.common_tags
}