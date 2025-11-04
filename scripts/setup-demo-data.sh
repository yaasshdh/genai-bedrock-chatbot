#!/bin/bash

set -e

PROFILE="dev_ysshd"
STACK_NAME="ChatbotWebsiteStack-demo"

echo "Setting up demo data for Bedrock chatbot..."

# Check if AWS CLI is configured
if ! aws sts get-caller-identity --profile $PROFILE >/dev/null 2>&1; then
    echo "Error: AWS CLI not configured for profile $PROFILE"
    echo "Please run: aws configure --profile $PROFILE"
    exit 1
fi

# Get bucket names from CloudFormation outputs
echo "Retrieving CloudFormation stack outputs..."
ATTACHMENT_BUCKET=$(aws cloudformation describe-stacks \
  --stack-name $STACK_NAME \
  --profile $PROFILE \
  --query "Stacks[0].Outputs[?OutputKey=='AttachmentBucketName'].OutputValue" \
  --output text 2>/dev/null)

if [ -z "$ATTACHMENT_BUCKET" ] || [ "$ATTACHMENT_BUCKET" = "None" ]; then
    echo "Error: Could not retrieve attachment bucket name from CloudFormation stack $STACK_NAME"
    echo "Please ensure the stack is deployed and has AttachmentBucketName output"
    exit 1
fi

echo "Attachment bucket: $ATTACHMENT_BUCKET"

# Check if demo data files exist
if [ ! -f "demo-data/financial_data.csv" ]; then
    echo "Error: demo-data/financial_data.csv not found"
    echo "Please ensure you're running this script from the project root directory"
    exit 1
fi

if [ ! -f "demo-data/table_metadata.txt" ]; then
    echo "Error: demo-data/table_metadata.txt not found"
    echo "Please ensure you're running this script from the project root directory"
    exit 1
fi

# Upload sample CSV to S3
echo "Uploading sample financial data..."
aws s3 cp demo-data/financial_data.csv \
  s3://$ATTACHMENT_BUCKET/demo-data/financial_data.csv \
  --profile $PROFILE

echo "Uploading table metadata..."
aws s3 cp demo-data/table_metadata.txt \
  s3://$ATTACHMENT_BUCKET/demo-data/table_metadata.txt \
  --profile $PROFILE

# Verify uploads
echo "Verifying uploads..."
aws s3 ls s3://$ATTACHMENT_BUCKET/demo-data/ --profile $PROFILE

echo ""
echo "Demo data setup complete!"
echo ""
echo "Files uploaded to S3:"
echo "- s3://$ATTACHMENT_BUCKET/demo-data/financial_data.csv"
echo "- s3://$ATTACHMENT_BUCKET/demo-data/table_metadata.txt"
echo ""
echo "Next steps:"
echo "1. Upload table_metadata.txt to Knowledge Base: code-generation-poc (UPMGEMLVYO)"
echo "2. Configure Bedrock Agent: code-generation-poc (UBXCD130UB) with SQL Action Group"
echo "3. Test Phase 3 demo: SQL queries against sales data"
echo "4. Test Phase 4 demo: Upload financial_data.csv for Code Interpreter analysis"