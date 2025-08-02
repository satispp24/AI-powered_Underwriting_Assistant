# Step Functions State Machine
resource "aws_sfn_state_machine" "underwriting_workflow" {
  name     = "underwriting-workflow"
  role_arn = aws_iam_role.step_functions_execution_role.arn

  definition = jsonencode({
    Comment = "AI-Powered Underwriting Assistant Workflow"
    StartAt = "ClassifyDocument"
    States = {
      ClassifyDocument = {
        Type       = "Task"
        Resource   = aws_lambda_function.classify.arn
        ResultPath = "$.classification"
        Next       = "DocumentTypeChoice"
      }
      DocumentTypeChoice = {
        Type = "Choice"
        Choices = [
          {
            Variable     = "$.classification.classification"
            StringEquals = "ACORD_FORM"
            Next         = "ExtractWithBDA"
          },
          {
            Variable     = "$.classification.classification"
            StringEquals = "CRIME_REPORT"
            Next         = "ExtractWithBDA"
          }
        ]
        Default = "ExtractWithBedrock"
      }
      ExtractWithBedrock = {
        Type     = "Task"
        Resource = aws_lambda_function.bedrock_extract.arn
        Parameters = {
          "detail" = {
            "bucket" = {
              "name.$" = "$.detail.bucket.name"
            }
            "object" = {
              "key.$" = "$.detail.object.key"
            }
          }
          "classification.$" = "$.classification"
        }
        ResultPath = "$.extraction"
        Next       = "AnalyzeData"
      }
      ExtractWithBDA = {
        Type     = "Task"
        Resource = aws_lambda_function.bda_extract.arn
        Parameters = {
          "detail" = {
            "bucket" = {
              "name.$" = "$.detail.bucket.name"
            }
            "object" = {
              "key.$" = "$.detail.object.key"
            }
          }
          "classification.$" = "$.classification"
        }
        ResultPath = "$.extraction"
        Next       = "AnalyzeData"
      }
      AnalyzeData = {
        Type       = "Task"
        Resource   = aws_lambda_function.analyze.arn
        ResultPath = "$.analysis"
        Next       = "TakeAction"
      }
      TakeAction = {
        Type     = "Task"
        Resource = aws_lambda_function.act.arn
        End      = true
      }
    }
  })

  tags = local.common_tags
}