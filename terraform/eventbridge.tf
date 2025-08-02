# IAM Role for EventBridge to start Step Functions
resource "aws_iam_role" "eventbridge_rule_role" {
  name = "uw-workshop-eventbridge-sfn-role-${local.region}"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Principal = {
          Service = "events.amazonaws.com"
        }
        Action = "sts:AssumeRole"
      }
    ]
  })

  tags = local.common_tags
}

resource "aws_iam_role_policy" "eventbridge_step_functions_policy" {
  name = "StartStepFunctionExecutionPolicy"
  role = aws_iam_role.eventbridge_rule_role.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect   = "Allow"
        Action   = "states:StartExecution"
        Resource = aws_sfn_state_machine.underwriting_workflow.arn
      }
    ]
  })
}

# EventBridge Rule for S3 to Step Functions
resource "aws_cloudwatch_event_rule" "s3_to_step_functions" {
  name        = "S3ToStepFunctionsRule"
  description = "Rule to trigger Step Function when a new object is created in S3"

  event_pattern = jsonencode({
    source      = ["aws.s3"]
    detail-type = ["Object Created"]
    detail = {
      bucket = {
        name = [aws_s3_bucket.document_bucket.id]
      }
      object = {
        size = [{
          numeric = [">", 0]
        }]
      }
    }
  })

  tags = local.common_tags
}

resource "aws_cloudwatch_event_target" "step_functions_target" {
  rule      = aws_cloudwatch_event_rule.s3_to_step_functions.name
  target_id = "UnderwritingWorkflowTarget"
  arn       = aws_sfn_state_machine.underwriting_workflow.arn
  role_arn  = aws_iam_role.eventbridge_rule_role.arn

  input_transformer {
    input_paths = {
      s3_bucket = "$.detail.bucket.name"
      s3_key    = "$.detail.object.key"
    }
    input_template = jsonencode({
      detail = {
        bucket = {
          name = "<s3_bucket>"
        }
        object = {
          key = "<s3_key>"
        }
      }
      classification = "OTHER"
    })
  }
}