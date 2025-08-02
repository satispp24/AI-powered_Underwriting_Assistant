# AI-Powered Underwriting Assistant - Production Ready

A complete AI-powered underwriting assistant built with AWS services including Amazon Bedrock, Step Functions, and Lambda. This production-ready solution automates document processing, classification, extraction, and analysis for insurance underwriting workflows.

**GitHub Repository:** https://github.com/satispp24/AI-powered_Underwriting_Assistant.git

## What's Included

- `terraform/` - Terraform configuration files for infrastructure deployment
- `assets/` directory containing:
  - `pdf-tools-py312.zip` - Lambda layer for PDF processing
  - `boto3_lambda_layer.zip` - Lambda layer for Boto3
  - `strands-sdk-py312.zip` - Lambda layer for Strands SDK
  - `frontend/` - Frontend application files

## Prerequisites

- Terraform >= 1.0
- AWS CLI installed and configured
- Admin AWS permissions (recommended)
- AWS account with access to:
  - Amazon Bedrock (Claude 3.5 Sonnet)
  - AWS Lambda, S3, API Gateway
  - AWS Step Functions, DynamoDB
  - Amazon CloudFront, EventBridge

## Deployment Instructions

### Terraform Deployment

This workshop uses **Terraform** for infrastructure deployment. See the [terraform/README.md](terraform/README.md) for detailed deployment instructions.

#### Quick Start

1. **Navigate to terraform directory:**
   ```bash
   cd terraform
   ```

2. **Basic deployment:**
   ```bash
   ./deploy.sh
   ```

3. **Cleanup when finished:**
   ```bash
   ./deploy.sh --destroy
   ```

## Features

### ✅ Complete AI Pipeline
- **Document Classification** - Automatically identifies document types using Claude 3.5 Sonnet
- **Data Extraction** - Extracts structured data from PDFs with multimodal AI processing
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

## Post-Deployment Setup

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
For advanced document extraction, set up Bedrock Data Automation:
1. Create BDA project in Bedrock console
2. Update `BDA_PROJECT_ARN` in Lambda environment variables

## Architecture

```
Document Upload → S3 → EventBridge → Step Functions
                                         ↓
    Classification → Extraction → Analysis → Action
         ↓              ↓           ↓        ↓
    Claude 3.5     Claude 3.5   Claude 3.5  Output
```

**Components:**
- **Frontend**: React app hosted on S3/CloudFront
- **API**: API Gateway with Lambda integration
- **Processing**: Step Functions orchestrating Lambda functions
- **AI**: Amazon Bedrock with Claude 3.5 Sonnet
- **Storage**: S3 for documents, DynamoDB for job tracking

## Outputs

After deployment:
- **CloudFrontURL** - Web application access point
- **ApiGatewayURL** - Backend API endpoint
- **DocumentBucketName** - S3 bucket for uploads
- **JobsTableName** - DynamoDB job tracking tablent distribution for frontend hosting
- DynamoDB table for job tracking
- Chat functionality powered by Amazon Bedrock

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
cd terraform
./deploy.sh --destroy
```

⚠️ Always clean up when finished to avoid ongoing charges! 