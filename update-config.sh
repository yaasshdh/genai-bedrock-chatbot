#!/bin/bash

# Script to update the React app configuration with AWS CloudFormation outputs
# This fixes the "Invalid user pool id provided" error

set -e

# Set default region if not already set
export AWS_DEFAULT_REGION=${AWS_DEFAULT_REGION:-us-east-1}
export AWS_PROFILE=${AWS_PROFILE:-grace-beta}

echo "Updating React app configuration..."

# Get CloudFormation stack outputs
echo "Fetching CloudFormation outputs..."
# Try to find the stack dynamically, fallback to demo suffix
STACK_NAME=$(aws cloudformation list-stacks --region $AWS_DEFAULT_REGION --query 'StackSummaries[?starts_with(StackName, `ChatbotWebsiteStack`) && StackStatus != `DELETE_COMPLETE`].StackName' --output text | head -n 1)
if [ -z "$STACK_NAME" ]; then
    echo "No ChatbotWebsiteStack found. Using default name."
    STACK_NAME="ChatbotWebsiteStack-demo"
fi
echo "Using stack: $STACK_NAME"

# Extract values from CloudFormation outputs
REGION=$(aws cloudformation describe-stacks --stack-name $STACK_NAME --region $AWS_DEFAULT_REGION --query 'Stacks[0].Outputs[?OutputKey==`region`].OutputValue' --output text)
USER_POOL_ID=$(aws cloudformation describe-stacks --stack-name $STACK_NAME --region $AWS_DEFAULT_REGION --query 'Stacks[0].Outputs[?OutputKey==`userpoolid`].OutputValue' --output text)
USER_POOL_CLIENT_ID=$(aws cloudformation describe-stacks --stack-name $STACK_NAME --region $AWS_DEFAULT_REGION --query 'Stacks[0].Outputs[?OutputKey==`userpoolclientid`].OutputValue' --output text)
RUM_IDENTITY_POOL_ID=$(aws cloudformation describe-stacks --stack-name $STACK_NAME --region $AWS_DEFAULT_REGION --query 'Stacks[0].Outputs[?OutputKey==`rumidentitypoolid`].OutputValue' --output text)
CHATBOT_URL=$(aws cloudformation describe-stacks --stack-name $STACK_NAME --region $AWS_DEFAULT_REGION --query 'Stacks[0].Outputs[?OutputKey==`AWSChatBotURL`].OutputValue' --output text)
RUM_APP_MONITOR_ARN=$(aws cloudformation describe-stacks --stack-name $STACK_NAME --region $AWS_DEFAULT_REGION --query 'Stacks[0].Outputs[?OutputKey==`RUMAppMonitorARN`].OutputValue' --output text)
RUM_APPLICATION_ID=$(echo $RUM_APP_MONITOR_ARN | awk -F/ '{print $NF}')
S3_BUCKET=$(aws cloudformation describe-stacks --stack-name $STACK_NAME --region $AWS_DEFAULT_REGION --query 'Stacks[0].Outputs[?OutputKey==`s3bucket`].OutputValue' --output text)
WEBSOCKET_ENDPOINT=$(aws cloudformation describe-stacks --stack-name $STACK_NAME --region $AWS_DEFAULT_REGION --query 'Stacks[0].Outputs[?OutputKey==`websocketapiendpoint`].OutputValue' --output text)

echo "Found configuration values:"
echo "  Region: $REGION"
echo "  User Pool ID: $USER_POOL_ID"
echo "  User Pool Client ID: $USER_POOL_CLIENT_ID"
echo "  WebSocket Endpoint: $WEBSOCKET_ENDPOINT"
echo "  Chatbot URL: $CHATBOT_URL"

# Update config.json
CONFIG_FILE="cdk/react-chatbot/src/config.json"
cat > $CONFIG_FILE << EOF
{
  "aws_project_region": "$REGION",
  "aws_cognito_region": "$REGION",
  "aws_user_pools_id": "$USER_POOL_ID",
  "aws_user_pools_web_client_id": "$USER_POOL_CLIENT_ID",
  "rum_application_id":"$RUM_APPLICATION_ID",
  "rum_application_version":"1.0.0",
  "rum_application_region":"$REGION",
  "rum_identity_pool_id":"$RUM_IDENTITY_POOL_ID",
  "sentry_dsn":"null",
  "aws_chatbot_url":"$CHATBOT_URL"
}
EOF

echo "Updated $CONFIG_FILE"

# Update variables.js with WebSocket URL
VARIABLES_FILE="cdk/react-chatbot/src/variables.js"
cat > $VARIABLES_FILE << EOF
const websocketUrl = '$WEBSOCKET_ENDPOINT';

export { websocketUrl };
EOF

echo "Updated $VARIABLES_FILE"

# Rebuild and deploy React app
echo "Building React application..."
cd cdk/react-chatbot
npm run build

echo "Deploying to S3..."
cd ../static-website-source
aws s3 sync . s3://$S3_BUCKET/ --delete --region $AWS_DEFAULT_REGION

echo "✅ Configuration updated and deployed successfully!"
echo "🌐 Visit your chatbot at: $CHATBOT_URL"