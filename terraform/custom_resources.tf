# Custom Resource to trigger frontend deployment
resource "null_resource" "frontend_deployment" {
  depends_on = [
    aws_lambda_function.frontend_deployment,
    aws_s3_bucket.frontend_bucket
  ]

  provisioner "local-exec" {
    command = <<-EOT
      aws lambda invoke \
        --function-name ${aws_lambda_function.frontend_deployment.function_name} \
        --payload '{"RequestType": "Create", "ResourceProperties": {"DestBucket": "${aws_s3_bucket.frontend_bucket.id}"}, "ResponseURL": "https://httpbin.org/put", "StackId": "terraform-stack", "RequestId": "terraform-request", "LogicalResourceId": "FrontendDeployment"}' \
        --region ${local.region} \
        response.json
    EOT
  }

  triggers = {
    bucket_name = aws_s3_bucket.frontend_bucket.id
    version     = "${var.stack_name}-${local.region}-v1"
  }
}