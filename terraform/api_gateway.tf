# API Gateway REST API
resource "aws_api_gateway_rest_api" "underwriting_api" {
  name        = "uw-workshop-api"
  description = "API for the AI Underwriting Assistant"

  endpoint_configuration {
    types = ["REGIONAL"]
  }

  minimum_compression_size = 0

  tags = local.common_tags
}

# API Gateway Resources (Paths)
resource "aws_api_gateway_resource" "api" {
  rest_api_id = aws_api_gateway_rest_api.underwriting_api.id
  parent_id   = aws_api_gateway_rest_api.underwriting_api.root_resource_id
  path_part   = "api"
}

resource "aws_api_gateway_resource" "documents" {
  rest_api_id = aws_api_gateway_rest_api.underwriting_api.id
  parent_id   = aws_api_gateway_resource.api.id
  path_part   = "documents"
}

resource "aws_api_gateway_resource" "upload" {
  rest_api_id = aws_api_gateway_rest_api.underwriting_api.id
  parent_id   = aws_api_gateway_resource.documents.id
  path_part   = "upload"
}

resource "aws_api_gateway_resource" "jobs" {
  rest_api_id = aws_api_gateway_rest_api.underwriting_api.id
  parent_id   = aws_api_gateway_resource.api.id
  path_part   = "jobs"
}

resource "aws_api_gateway_resource" "job_item" {
  rest_api_id = aws_api_gateway_rest_api.underwriting_api.id
  parent_id   = aws_api_gateway_resource.jobs.id
  path_part   = "{jobId}"
}

resource "aws_api_gateway_resource" "status_parent" {
  rest_api_id = aws_api_gateway_rest_api.underwriting_api.id
  parent_id   = aws_api_gateway_resource.documents.id
  path_part   = "status"
}

resource "aws_api_gateway_resource" "status" {
  rest_api_id = aws_api_gateway_rest_api.underwriting_api.id
  parent_id   = aws_api_gateway_resource.status_parent.id
  path_part   = "{executionArn}"
}

resource "aws_api_gateway_resource" "chat" {
  rest_api_id = aws_api_gateway_rest_api.underwriting_api.id
  parent_id   = aws_api_gateway_resource.api.id
  path_part   = "chat"
}

resource "aws_api_gateway_resource" "chat_job_item" {
  rest_api_id = aws_api_gateway_rest_api.underwriting_api.id
  parent_id   = aws_api_gateway_resource.chat.id
  path_part   = "{jobId}"
}

# API Gateway Methods
resource "aws_api_gateway_method" "upload_post" {
  rest_api_id   = aws_api_gateway_rest_api.underwriting_api.id
  resource_id   = aws_api_gateway_resource.upload.id
  http_method   = "POST"
  authorization = "NONE"
}

resource "aws_api_gateway_integration" "upload_post" {
  rest_api_id = aws_api_gateway_rest_api.underwriting_api.id
  resource_id = aws_api_gateway_resource.upload.id
  http_method = aws_api_gateway_method.upload_post.http_method

  integration_http_method = "POST"
  type                    = "AWS_PROXY"
  uri                     = aws_lambda_function.api_handler.invoke_arn
}

resource "aws_api_gateway_method" "get_job" {
  rest_api_id   = aws_api_gateway_rest_api.underwriting_api.id
  resource_id   = aws_api_gateway_resource.job_item.id
  http_method   = "GET"
  authorization = "NONE"
}

resource "aws_api_gateway_integration" "get_job" {
  rest_api_id = aws_api_gateway_rest_api.underwriting_api.id
  resource_id = aws_api_gateway_resource.job_item.id
  http_method = aws_api_gateway_method.get_job.http_method

  integration_http_method = "POST"
  type                    = "AWS_PROXY"
  uri                     = aws_lambda_function.api_handler.invoke_arn
}

resource "aws_api_gateway_method" "status_get" {
  rest_api_id   = aws_api_gateway_rest_api.underwriting_api.id
  resource_id   = aws_api_gateway_resource.status.id
  http_method   = "GET"
  authorization = "NONE"
}

resource "aws_api_gateway_integration" "status_get" {
  rest_api_id = aws_api_gateway_rest_api.underwriting_api.id
  resource_id = aws_api_gateway_resource.status.id
  http_method = aws_api_gateway_method.status_get.http_method

  integration_http_method = "POST"
  type                    = "AWS_PROXY"
  uri                     = aws_lambda_function.api_handler.invoke_arn
}

resource "aws_api_gateway_method" "chat_post" {
  rest_api_id   = aws_api_gateway_rest_api.underwriting_api.id
  resource_id   = aws_api_gateway_resource.chat_job_item.id
  http_method   = "POST"
  authorization = "NONE"
}

resource "aws_api_gateway_integration" "chat_post" {
  rest_api_id = aws_api_gateway_rest_api.underwriting_api.id
  resource_id = aws_api_gateway_resource.chat_job_item.id
  http_method = aws_api_gateway_method.chat_post.http_method

  integration_http_method = "POST"
  type                    = "AWS_PROXY"
  uri                     = aws_lambda_function.chat.invoke_arn
}

# CORS Options Methods
resource "aws_api_gateway_method" "upload_options" {
  rest_api_id   = aws_api_gateway_rest_api.underwriting_api.id
  resource_id   = aws_api_gateway_resource.upload.id
  http_method   = "OPTIONS"
  authorization = "NONE"
}

resource "aws_api_gateway_integration" "upload_options" {
  rest_api_id = aws_api_gateway_rest_api.underwriting_api.id
  resource_id = aws_api_gateway_resource.upload.id
  http_method = aws_api_gateway_method.upload_options.http_method

  type = "MOCK"

  request_templates = {
    "application/json" = "{\"statusCode\": 200}"
  }
}

resource "aws_api_gateway_method_response" "upload_options" {
  rest_api_id = aws_api_gateway_rest_api.underwriting_api.id
  resource_id = aws_api_gateway_resource.upload.id
  http_method = aws_api_gateway_method.upload_options.http_method
  status_code = "200"

  response_parameters = {
    "method.response.header.Access-Control-Allow-Headers" = false
    "method.response.header.Access-Control-Allow-Methods" = false
    "method.response.header.Access-Control-Allow-Origin"  = false
  }
}

resource "aws_api_gateway_integration_response" "upload_options" {
  rest_api_id = aws_api_gateway_rest_api.underwriting_api.id
  resource_id = aws_api_gateway_resource.upload.id
  http_method = aws_api_gateway_method.upload_options.http_method
  status_code = aws_api_gateway_method_response.upload_options.status_code

  response_parameters = {
    "method.response.header.Access-Control-Allow-Headers" = "'Content-Type,X-Amz-Date,Authorization,X-Api-Key,X-Amz-Security-Token'"
    "method.response.header.Access-Control-Allow-Methods" = "'POST,OPTIONS'"
    "method.response.header.Access-Control-Allow-Origin"  = "'*'"
  }

  response_templates = {
    "application/json" = ""
  }
}

resource "aws_api_gateway_method" "job_item_options" {
  rest_api_id   = aws_api_gateway_rest_api.underwriting_api.id
  resource_id   = aws_api_gateway_resource.job_item.id
  http_method   = "OPTIONS"
  authorization = "NONE"
}

resource "aws_api_gateway_integration" "job_item_options" {
  rest_api_id = aws_api_gateway_rest_api.underwriting_api.id
  resource_id = aws_api_gateway_resource.job_item.id
  http_method = aws_api_gateway_method.job_item_options.http_method

  type = "MOCK"

  request_templates = {
    "application/json" = "{\"statusCode\": 200}"
  }
}

resource "aws_api_gateway_method_response" "job_item_options" {
  rest_api_id = aws_api_gateway_rest_api.underwriting_api.id
  resource_id = aws_api_gateway_resource.job_item.id
  http_method = aws_api_gateway_method.job_item_options.http_method
  status_code = "200"

  response_parameters = {
    "method.response.header.Access-Control-Allow-Headers" = false
    "method.response.header.Access-Control-Allow-Methods" = false
    "method.response.header.Access-Control-Allow-Origin"  = false
  }
}

resource "aws_api_gateway_integration_response" "job_item_options" {
  rest_api_id = aws_api_gateway_rest_api.underwriting_api.id
  resource_id = aws_api_gateway_resource.job_item.id
  http_method = aws_api_gateway_method.job_item_options.http_method
  status_code = aws_api_gateway_method_response.job_item_options.status_code

  response_parameters = {
    "method.response.header.Access-Control-Allow-Headers" = "'Content-Type,X-Amz-Date,Authorization,X-Api-Key,X-Amz-Security-Token'"
    "method.response.header.Access-Control-Allow-Methods" = "'GET,OPTIONS'"
    "method.response.header.Access-Control-Allow-Origin"  = "'*'"
  }

  response_templates = {
    "application/json" = ""
  }
}

resource "aws_api_gateway_method" "status_options" {
  rest_api_id   = aws_api_gateway_rest_api.underwriting_api.id
  resource_id   = aws_api_gateway_resource.status.id
  http_method   = "OPTIONS"
  authorization = "NONE"
}

resource "aws_api_gateway_integration" "status_options" {
  rest_api_id = aws_api_gateway_rest_api.underwriting_api.id
  resource_id = aws_api_gateway_resource.status.id
  http_method = aws_api_gateway_method.status_options.http_method

  type = "MOCK"

  request_templates = {
    "application/json" = "{\"statusCode\": 200}"
  }
}

resource "aws_api_gateway_method_response" "status_options" {
  rest_api_id = aws_api_gateway_rest_api.underwriting_api.id
  resource_id = aws_api_gateway_resource.status.id
  http_method = aws_api_gateway_method.status_options.http_method
  status_code = "200"

  response_parameters = {
    "method.response.header.Access-Control-Allow-Headers" = false
    "method.response.header.Access-Control-Allow-Methods" = false
    "method.response.header.Access-Control-Allow-Origin"  = false
  }
}

resource "aws_api_gateway_integration_response" "status_options" {
  rest_api_id = aws_api_gateway_rest_api.underwriting_api.id
  resource_id = aws_api_gateway_resource.status.id
  http_method = aws_api_gateway_method.status_options.http_method
  status_code = aws_api_gateway_method_response.status_options.status_code

  response_parameters = {
    "method.response.header.Access-Control-Allow-Headers" = "'Content-Type,X-Amz-Date,Authorization,X-Api-Key,X-Amz-Security-Token'"
    "method.response.header.Access-Control-Allow-Methods" = "'GET,OPTIONS'"
    "method.response.header.Access-Control-Allow-Origin"  = "'*'"
  }

  response_templates = {
    "application/json" = ""
  }
}

resource "aws_api_gateway_method" "chat_options" {
  rest_api_id   = aws_api_gateway_rest_api.underwriting_api.id
  resource_id   = aws_api_gateway_resource.chat_job_item.id
  http_method   = "OPTIONS"
  authorization = "NONE"
}

resource "aws_api_gateway_integration" "chat_options" {
  rest_api_id = aws_api_gateway_rest_api.underwriting_api.id
  resource_id = aws_api_gateway_resource.chat_job_item.id
  http_method = aws_api_gateway_method.chat_options.http_method

  type = "MOCK"

  request_templates = {
    "application/json" = "{\"statusCode\": 200}"
  }
}

resource "aws_api_gateway_method_response" "chat_options" {
  rest_api_id = aws_api_gateway_rest_api.underwriting_api.id
  resource_id = aws_api_gateway_resource.chat_job_item.id
  http_method = aws_api_gateway_method.chat_options.http_method
  status_code = "200"

  response_parameters = {
    "method.response.header.Access-Control-Allow-Headers" = false
    "method.response.header.Access-Control-Allow-Methods" = false
    "method.response.header.Access-Control-Allow-Origin"  = false
  }
}

resource "aws_api_gateway_integration_response" "chat_options" {
  rest_api_id = aws_api_gateway_rest_api.underwriting_api.id
  resource_id = aws_api_gateway_resource.chat_job_item.id
  http_method = aws_api_gateway_method.chat_options.http_method
  status_code = aws_api_gateway_method_response.chat_options.status_code

  response_parameters = {
    "method.response.header.Access-Control-Allow-Headers" = "'Content-Type,X-Amz-Date,Authorization,X-Api-Key,X-Amz-Security-Token'"
    "method.response.header.Access-Control-Allow-Methods" = "'POST,OPTIONS'"
    "method.response.header.Access-Control-Allow-Origin"  = "'*'"
  }

  response_templates = {
    "application/json" = ""
  }
}

# Lambda Permissions for API Gateway
resource "aws_lambda_permission" "api_handler_lambda_permission" {
  statement_id  = "AllowExecutionFromAPIGateway"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.api_handler.function_name
  principal     = "apigateway.amazonaws.com"
  source_arn    = "${aws_api_gateway_rest_api.underwriting_api.execution_arn}/*/*/*"
}

resource "aws_lambda_permission" "chat_lambda_permission" {
  statement_id  = "AllowExecutionFromAPIGateway"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.chat.function_name
  principal     = "apigateway.amazonaws.com"
  source_arn    = "${aws_api_gateway_rest_api.underwriting_api.execution_arn}/*/POST/api/chat/*"
}

# API Gateway Deployment
resource "aws_api_gateway_deployment" "api_deployment" {
  depends_on = [
    aws_api_gateway_method.upload_post,
    aws_api_gateway_method.get_job,
    aws_api_gateway_method.status_get,
    aws_api_gateway_method.chat_post,
    aws_api_gateway_method.upload_options,
    aws_api_gateway_method.job_item_options,
    aws_api_gateway_method.status_options,
    aws_api_gateway_method.chat_options,
    aws_api_gateway_integration.upload_post,
    aws_api_gateway_integration.get_job,
    aws_api_gateway_integration.status_get,
    aws_api_gateway_integration.chat_post,
    aws_api_gateway_integration.upload_options,
    aws_api_gateway_integration.job_item_options,
    aws_api_gateway_integration.status_options,
    aws_api_gateway_integration.chat_options
  ]

  rest_api_id = aws_api_gateway_rest_api.underwriting_api.id
  stage_name  = "prod"

  description = "Deployment at ${var.stack_name}-${local.region}-v2025060315-jobs-api"

  lifecycle {
    create_before_destroy = true
  }
}