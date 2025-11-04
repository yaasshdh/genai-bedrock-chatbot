# Deployment Baseline Documentation

## Deployment Details
- **Profile Used**: grace-beta
- **Stack Name**: ChatbotWebsiteStack-demo
- **Region**: us-east-1
- **Account**: 241792015048
- **Git Version**: 0e011fef8d6c4e1db88864031e0bb2a1f79c40e5

## Resource Names and URLs

### Frontend
- **Chatbot URL**: https://d2o6p0i09ussw7.cloudfront.net
- **CloudFront Distribution**: d2o6p0i09ussw7.cloudfront.net

### APIs
- **REST API Endpoint**: https://wtlbwxjrlh.execute-api.us-east-1.amazonaws.com/rest/
- **WebSocket API Endpoint**: wss://uubiyrwkoj.execute-api.us-east-1.amazonaws.com/ws

### Storage
- **S3 Bucket**: chatbotwebsitestack-demo-genaichatbots3bucketconte-upzb5wss03ix

### Authentication
- **User Pool ID**: us-east-1_PFKYt3qWc
- **User Pool Client ID**: 63tdu1qscl3o95e83fse3c8gfl
- **Identity Pool ID**: us-east-1:00786875-ed6c-4f8c-855c-cf7b920e2c06

### Monitoring
- **RUM Application ID**: us-east-1:00786875-ed6c-4f8c-855c-cf7b920e2c06
- **RUM App Monitor ARN**: arn:aws:rum:us-east-1:241792015048:appmonitor/1a724ade-df12-49ca-9731-a63d2047b205

### CloudWatch Logs
- **Live Tail URL**: Available for all Lambda functions (see CloudFormation outputs)

## Deployment Status
✅ **Deployment Successful**: All resources created successfully
✅ **Virtual Environment**: Created and activated
✅ **Dependencies**: Installed (CDK, Python packages, Node.js packages)
✅ **AWS Profile**: Configured with grace-beta profile
✅ **Stack Deployment**: ChatbotWebsiteStack-demo deployed successfully
✅ **React Build**: Frontend built and deployed to S3

## Baseline Functionality Testing Results

### ✅ Website Access
- **Status**: Successfully accessible
- **URL**: https://d2o6p0i09ussw7.cloudfront.net
- **Response**: HTTP 200 OK
- **Content**: React application loaded successfully

### ✅ Available Bedrock Models
The deployment has access to multiple Bedrock models including:

**Claude Models:**
- Claude 4 Sonnet, Haiku 4.5, Sonnet 4.5, Opus 4.1
- Claude 3.5 Sonnet v2, Claude 3.7 Sonnet
- Claude 3 Sonnet, Haiku, Opus (various context lengths)
- Claude v2 and Claude Instant

**Amazon Titan Models:**
- Titan Text (Large, Lite, Express)
- Titan Image Generator (v1, v2)
- Titan Embeddings (Text, Multimodal)

**Meta Llama Models:**
- Llama 3.2 (1B, 11B, 90B Instruct)
- Llama 3.1 (8B, 70B Instruct)
- Llama 3 (8B, 70B Instruct)

### ✅ Infrastructure Components
- **S3 Bucket**: Files successfully synced to S3
- **CloudFront**: CDN distribution working properly
- **API Gateway**: REST and WebSocket endpoints deployed
- **Lambda Functions**: All functions deployed successfully
- **Cognito**: User Pool and Identity Pool configured
- **DynamoDB**: Tables created for conversations and configuration

### 📋 Ready for Enhancement
The baseline deployment is complete and ready for the planned enhancements:
- Multi-modal capabilities (image/video generation)
- Enhanced conversation management
- Bedrock Agents integration
- File upload functionality
- Real-time WebSocket communication

All infrastructure components are in place and the application is accessible for testing and further development.