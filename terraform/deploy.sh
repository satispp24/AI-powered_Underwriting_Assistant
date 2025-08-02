#!/bin/bash

# Terraform deployment script for AI Underwriting Workshop

set -e

# Default values
REGION="us-east-1"
STACK_NAME="ai-underwriting-workshop"
ENVIRONMENT="dev"
ACTION="apply"

# Function to show usage
show_help() {
    cat << EOF
Usage: $0 [OPTIONS]

Deploy the AI Underwriting Workshop using Terraform

OPTIONS:
    --region REGION         AWS region (default: us-east-1)
    --stack-name NAME       Stack name (default: ai-underwriting-workshop)
    --environment ENV       Environment (default: dev)
    --plan                  Run terraform plan only
    --destroy               Destroy the infrastructure
    --help                  Show this help message

EXAMPLES:
    $0                                          # Deploy with defaults
    $0 --region us-west-2 --stack-name my-stack # Deploy to us-west-2
    $0 --plan                                   # Plan only
    $0 --destroy                               # Destroy infrastructure
EOF
}

# Parse command line arguments
while [[ $# -gt 0 ]]; do
    case $1 in
        --region)
            REGION="$2"
            shift 2
            ;;
        --stack-name)
            STACK_NAME="$2"
            shift 2
            ;;
        --environment)
            ENVIRONMENT="$2"
            shift 2
            ;;
        --plan)
            ACTION="plan"
            shift
            ;;
        --destroy)
            ACTION="destroy"
            shift
            ;;
        --help)
            show_help
            exit 0
            ;;
        *)
            echo "Unknown option: $1"
            show_help
            exit 1
            ;;
    esac
done

echo "🚀 AI Underwriting Workshop Terraform Deployment"
echo "================================================"
echo "Region: $REGION"
echo "Stack Name: $STACK_NAME"
echo "Environment: $ENVIRONMENT"
echo "Action: $ACTION"
echo ""

# Check prerequisites
echo "✅ Checking prerequisites..."

# Check if AWS CLI is installed
if ! command -v aws &> /dev/null; then
    echo "❌ AWS CLI is not installed. Please install it first."
    exit 1
fi

# Check if Terraform is installed
if ! command -v terraform &> /dev/null; then
    echo "❌ Terraform is not installed. Please install it first."
    exit 1
fi

# Check AWS credentials
if ! aws sts get-caller-identity &> /dev/null; then
    echo "❌ AWS credentials not configured. Please run 'aws configure' first."
    exit 1
fi

# Check if required asset files exist
REQUIRED_FILES=(
    "../assets/pdf-tools-py312.zip"
    "../assets/boto3_lambda_layer.zip"
    "../assets/strands-sdk-py312.zip"
    "../assets/frontend.zip"
)

for file in "${REQUIRED_FILES[@]}"; do
    if [[ ! -f "$file" ]]; then
        echo "❌ Required file not found: $file"
        echo "Please ensure all asset files are present in the assets directory."
        exit 1
    fi
done

echo "✅ All prerequisites met!"
echo ""

# Create terraform.tfvars if it doesn't exist
if [[ ! -f "terraform.tfvars" ]]; then
    echo "📝 Creating terraform.tfvars..."
    cat > terraform.tfvars << EOF
aws_region = "$REGION"
environment = "$ENVIRONMENT"
stack_name = "$STACK_NAME"
EOF
fi

# Initialize Terraform
echo "🔧 Initializing Terraform..."
terraform init

# Validate Terraform configuration
echo "🔍 Validating Terraform configuration..."
terraform validate

# Execute the requested action
case $ACTION in
    plan)
        echo "📋 Running Terraform plan..."
        terraform plan
        ;;
    apply)
        echo "🚀 Deploying infrastructure..."
        terraform apply -auto-approve
        
        echo ""
        echo "🎉 Deployment completed successfully!"
        echo ""
        echo "📊 Outputs:"
        terraform output
        
        echo ""
        echo "🔗 Next Steps:"
        echo "1. Enable Bedrock Models in the AWS Console"
        echo "2. Navigate to Amazon Bedrock > Model Access"
        echo "3. Enable Claude 3.5 Sonnet and other required models"
        echo ""
        echo "💡 Access your application at the CloudFront URL above"
        ;;
    destroy)
        echo "🗑️  Destroying infrastructure..."
        echo "⚠️  This will delete all resources. Are you sure? (y/N)"
        read -r response
        if [[ "$response" =~ ^[Yy]$ ]]; then
            terraform destroy -auto-approve
            echo "✅ Infrastructure destroyed successfully!"
        else
            echo "❌ Destruction cancelled."
        fi
        ;;
esac

echo ""
echo "✨ Done!"