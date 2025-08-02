# AI-Powered Underwriting Assistant - Terraform

Terraform configuration for deploying a production-ready AI-powered underwriting assistant with complete document processing pipeline.

**GitHub Repository:** https://github.com/satispp24/AI-powered_Underwriting_Assistant.git

## What's Included

- **Terraform Configuration Files:**
  - `main.tf` - Provider configuration and common data sources
  - `variables.tf` - Input variables
  - `s3.tf` - S3 buckets for document storage and frontend hosting
  - `cloudfront.tf` - CloudFront distribution and cache policies
  - `iam.tf` - IAM roles and policies
  - `lambda.tf` - Lambda functions and layers
  - `lambda_code.tf` - Lambda function source code archives
  - `api_gateway.tf` - API Gateway REST API configuration
  - `step_functions.tf` - Step Functions state machine
  - `dynamodb.tf` - DynamoDB table for job tracking
  - `eventbridge.tf` - EventBridge rules for S3 to Step Functions integration
  - `custom_resources.tf` - Custom resources for frontend deployment
  - `outputs.tf` - Output values

- **Supporting Files:**
  - `deploy.sh` - Automated deployment script
  - `terraform.tfvars.example` - Example variables file
  - `chat_lambda.py` - Chat Lambda function code
  - `frontend_deployment_lambda.py` - Frontend deployment Lambda code
  - `analyze_lambda.py` - Analysis Lambda function code
  - `bedrock_extract_lambda.py` - Extraction Lambda function code
  - `bda_extract_lambda.py` - BDA extraction Lambda function code

## Prerequisites

- Terraform >= 1.0
- AWS CLI installed and configured
- Admin AWS permissions (recommended)
- AWS account with access to:
  - Amazon Bedrock (Claude 3.5 Sonnet)
  - AWS Lambda, S3, API Gateway
  - AWS Step Functions, DynamoDB
  - Amazon CloudFront, EventBridge

## Required Assets

Ensure the following files exist in the `../assets/` directory:
- `pdf-tools-py312.zip` - Lambda layer for PDF processing
- `boto3_lambda_layer.zip` - Lambda layer for Boto3
- `strands-sdk-py312.zip` - Lambda layer for Strands SDK
- `frontend.zip` - Frontend application files

## Deployment Instructions

### Option 1: Using the Deployment Script (Recommended)

1. **Basic deployment:**
   ```bash
   ./deploy.sh
   ```

2. **Custom configuration:**
   ```bash
   ./deploy.sh --region us-west-2 --stack-name my-underwriting-stack --environment prod
   ```

3. **Plan only (dry run):**
   ```bash
   ./deploy.sh --plan
   ```

4. **Cleanup when finished:**
   ```bash
   ./deploy.sh --destroy
   ```

### Option 2: Manual Terraform Commands

1. **Copy and customize variables:**
   ```bash
   cp terraform.tfvars.example terraform.tfvars
   # Edit terraform.tfvars with your desired values
   ```

2. **Initialize Terraform:**
   ```bash
   terraform init
   ```

3. **Plan the deployment:**
   ```bash
   terraform plan
   ```

4. **Apply the configuration:**
   ```bash
   terraform apply
   ```

5. **View outputs:**
   ```bash
   terraform output
   ```

## Configuration Variables

| Variable | Description | Default |
|----------|-------------|---------|
| `aws_region` | AWS region for resources | `us-east-1` |
| `environment` | Environment name | `dev` |
| `stack_name` | Stack name for resource naming | `ai-underwriting-assistant` |

## Architecture

```
Document Upload → S3 → EventBridge → Step Functions
                                         ↓
    Classification → Extraction → Analysis → Action
         ↓              ↓           ↓        ↓
    Claude 3.5     Claude 3.5   Claude 3.5  Output
```

**Components:**
- **Frontend**: React app on S3/CloudFront
- **API**: API Gateway with Lambda integration
- **Processing**: Step Functions orchestrating Lambda functions
- **AI**: Amazon Bedrock with Claude 3.5 Sonnet
- **Storage**: S3 for documents, DynamoDB for job tracking

## Post-Deployment Steps

### 1. Enable Bedrock Models
1. Go to Amazon Bedrock console → Model Access
2. Enable Claude 3.5 Sonnet model
3. Wait for model access approval

### 2. Test the System
1. Access the CloudFront URL from Terraform outputs
2. Upload a test PDF document
3. Monitor Step Functions execution
4. View results in the web interface

### 3. Optional: Configure BDA
For advanced document extraction:
1. Create BDA project in Bedrock console
2. Update `BDA_PROJECT_ARN` in Lambda environment variables

## Features

### ✅ Complete AI Pipeline
- **Document Classification** - Identifies document types using Claude 3.5 Sonnet
- **Data Extraction** - Extracts structured data from PDFs with multimodal AI
- **Risk Analysis** - Comprehensive analysis with risk assessment and recommendations
- **Chat Interface** - AI-powered chat for document Q&A

### ✅ Production Architecture
- **Event-Driven Processing** - S3 → EventBridge → Step Functions workflow
- **Scalable Infrastructure** - Serverless Lambda functions with auto-scaling
- **Secure Storage** - S3 buckets with proper access controls
- **Real-time Updates** - DynamoDB for job tracking and status

### ✅ Document Support
- **ACORD Forms** - Insurance industry standard forms
- **Commercial Property Applications** - Property insurance applications
- **Financial Statements** - Balance sheets and income statements
- **Medical Reports** - Patient information and medical records
- **Crime Reports** - Property area crime statistics

## Outputs

After deployment:
- **CloudFrontURL** - Web application access point
- **ApiGatewayURL** - Backend API endpoint
- **DocumentBucketName** - S3 bucket for uploads
- **JobsTableName** - DynamoDB job tracking table

## Troubleshooting

- **Lambda layer issues**: Ensure the layer zip files are valid and properly formatted
- **Bedrock permissions**: Verify that your AWS account has access to Bedrock models
- **Frontend not loading**: Check CloudFront distribution status and S3 bucket permissions

## Cost Management

**Main Cost Drivers:**
- Amazon Bedrock (pay-per-token)
- Lambda invocations
- S3 storage and requests
- CloudFront data transfer

**Cleanup:**
```bash
./deploy.sh --destroy
```

⚠️ Always clean up when finished to avoid ongoing charges!