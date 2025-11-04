# Bedrock Demo Enhancement - Deployment Guide

## Overview

This guide provides step-by-step instructions for deploying the enhanced AWS Bedrock chatbot that supports a 4-phase educational demo called "The New Analyst's Journey". The deployment includes:

- **Phase 3**: Bedrock Agent with SQL Action Group for database queries
- **Phase 4**: Bedrock Agent with Code Interpreter for file analysis
- Enhanced UI with trace visualization
- Isolated deployment to `dev_ysshd` AWS profile

## Prerequisites

### Required Software
- AWS CLI v2 configured with `dev_ysshd` profile
- AWS CDK v2.0+ installed globally (`npm install -g aws-cdk`)
- Node.js 18+ and npm
- Python 3.13+ with pip
- Git

### AWS Account Requirements
- Access to AWS Bedrock service in target region
- Foundation model access enabled for Claude 3.5 Sonnet
- Sufficient IAM permissions for CDK deployment
- S3, Lambda, API Gateway, CloudFront, and DynamoDB permissions

### Verify Prerequisites

```bash
# Check AWS CLI and profile
aws --version
aws sts get-caller-identity --profile dev_ysshd

# Check CDK
cdk --version

# Check Node.js and Python
node --version
python3 --version
```

## Existing Resources

This deployment leverages existing Bedrock resources that are already configured:

### Bedrock Agent: code-generation-poc
- **Agent ID**: `UBXCD130UB`
- **Agent Alias**: `TSTALIASID` (Test Alias)
- **Status**: Already deployed and configured
- **Model**: Claude 3.5 Sonnet
- **Capabilities**: Ready for SQL Action Group and Code Interpreter integration

### Knowledge Base: code-generation-poc
- **Knowledge Base ID**: `UPMGEMLVYO`
- **Status**: Already deployed with sample data
- **Data Source**: Contains table metadata and documentation
- **Usage**: Supports Phase 2 RAG demonstrations

## Step-by-Step Deployment

### Step 1: Clone and Setup Repository

```bash
# Clone the repository
git clone <repository-url>
cd genai-bedrock-chatbot

# Make setup script executable and run
chmod +x setup.sh
./setup.sh
```

The setup script will:
- Create Python virtual environment
- Install CDK dependencies
- Install Lambda function dependencies
- Verify AWS configuration

### Step 2: Deploy Infrastructure

```bash
# Deploy to dev_ysshd profile with demo configuration
chmod +x deploy.sh
./deploy.sh dev_ysshd

# Alternative: Use CDK directly with demo context
export AWS_PROFILE=dev_ysshd
cdk deploy --context deploymentProfile=dev_ysshd --require-approval never
```

**Expected Deployment Time**: 10-15 minutes

### Step 3: Capture CloudFormation Outputs

After successful deployment, capture these critical outputs:

```bash
# Get stack outputs
aws cloudformation describe-stacks \
  --stack-name ChatbotWebsiteStack-demo \
  --profile dev_ysshd \
  --query "Stacks[0].Outputs"
```

**Key Outputs to Note**:
- `WebsiteURL`: CloudFront distribution URL for the chatbot
- `WebSocketEndpoint`: WebSocket API endpoint
- `AttachmentBucketName`: S3 bucket for file uploads
- `SQLActionLambdaArn`: Lambda ARN for SQL action group
- `BedrockAgentRoleArn`: IAM role ARN for agent configuration

### Step 4: Setup Demo Data

```bash
# Make demo data script executable and run
chmod +x scripts/setup-demo-data.sh
./scripts/setup-demo-data.sh
```

This script will:
- Upload `financial_data.csv` to the attachment bucket
- Prepare sample data for Phase 4 demonstrations
- Verify file accessibility

### Step 5: Configure Bedrock Agent

Since Bedrock Agents cannot be fully automated via CDK, manual configuration is required:

#### 5.1 Access Bedrock Console
1. Go to AWS Bedrock Console in your deployment region
2. Navigate to "Agents" section
3. Find the existing agent: **code-generation-poc** (`UBXCD130UB`)

#### 5.2 Add SQL Action Group
1. Click on the agent to edit
2. Go to "Action groups" section
3. Click "Add action group"
4. Configure:
   - **Name**: `sql-action-group`
   - **Description**: `Executes SQL queries against demo database`
   - **Action group type**: `Define with function details`
   - **Lambda function**: Use `SQLActionLambdaArn` from CloudFormation outputs
   - **Action group schema**: Upload `cdk/bedrock_agent_schemas/sql-action-schema.json`

#### 5.3 Enable Code Interpreter
1. In the agent configuration, go to "Advanced prompts"
2. Find "Code Interpreter" section
3. Toggle **Enable Code Interpreter** to ON
4. No additional configuration needed

#### 5.4 Set IAM Role for S3 Access
1. In agent configuration, go to "Agent resource role"
2. Select "Use an existing service role"
3. Enter the `BedrockAgentRoleArn` from CloudFormation outputs
4. This grants the agent permission to access uploaded files in S3

#### 5.5 Update Agent Instructions
Update the agent instructions to:
```
You are a helpful data analyst assistant. You can:

1. Execute SQL queries using the sql-action-group to analyze sales data
2. Analyze uploaded CSV files using Code Interpreter
3. Provide insights and visualizations based on data analysis
4. Answer questions about database schema and available data

When users ask about sales data, use SQL queries. When users upload files, use Code Interpreter to analyze them. Always explain your reasoning and show your work.
```

#### 5.6 Prepare and Deploy Agent
1. Click "Prepare" to validate configuration
2. Wait for preparation to complete (2-3 minutes)
3. Click "Deploy" to create/update the agent alias
4. Note the **Agent Alias ID** for testing

### Step 6: Verify Deployment

#### 6.1 Test Basic Functionality
1. Access the chatbot using the `WebsiteURL` from outputs
2. Verify the interface loads correctly
3. Test basic chat functionality with Bedrock models

#### 6.2 Test Phase 3: SQL Action Group
1. In the chatbot, select "Bedrock Agents" mode
2. Send query: `"What are the total sales by product?"`
3. Verify the agent invokes the SQL action group
4. Check that results are returned and displayed
5. Click "Show Trace" to verify trace data is captured

#### 6.3 Test Phase 4: Code Interpreter
1. Upload the sample `financial_data.csv` file
2. Send query: `"Analyze the uploaded financial data and create a summary"`
3. Verify the agent processes the file using Code Interpreter
4. Check that analysis results are returned
5. Click "Show Trace" to see code execution steps

## Agent Configuration Details

### Model Configuration
- **Foundation Model**: Claude 3.5 Sonnet (`anthropic.claude-3-5-sonnet-20241022-v2:0`)
- **Temperature**: 0.1 (for consistent analytical responses)
- **Max Tokens**: 4096
- **Top P**: 0.9

### Action Groups Configuration

#### SQL Action Group
- **Name**: `sql-action-group`
- **Lambda Function**: Auto-deployed via CDK
- **Schema**: OpenAPI 3.0 specification
- **Endpoint**: `/execute-query` (POST)
- **Parameters**: 
  - `query` (string, required): SQL SELECT statement

#### Sample SQL Queries for Testing
```sql
-- Total sales
SELECT SUM(amount) as total_sales FROM sales;

-- Sales by product
SELECT product, SUM(amount) as total_amount FROM sales GROUP BY product;

-- Recent sales
SELECT * FROM sales ORDER BY date DESC LIMIT 5;
```

### Code Interpreter Configuration
- **Status**: Enabled
- **File Access**: S3 bucket via IAM role
- **Supported Formats**: CSV, JSON, TXT, PDF
- **Python Libraries**: pandas, numpy, matplotlib, seaborn (pre-installed)

### IAM Role Permissions
The agent role includes:
```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Action": ["s3:GetObject"],
      "Resource": ["arn:aws:s3:::demo-attachment-bucket-*/*"]
    },
    {
      "Effect": "Allow",
      "Action": ["bedrock:InvokeModel"],
      "Resource": ["arn:aws:bedrock:*::foundation-model/*"]
    }
  ]
}
```

## Testing Checklist

### Phase 3 Testing (SQL Action Group)
- [ ] Agent appears in UI dropdown
- [ ] SQL query: "Show me all sales data"
- [ ] SQL query: "What are the total sales by product?"
- [ ] SQL query: "Which product has the highest sales?"
- [ ] Verify SQL action group is invoked in trace
- [ ] Verify results are formatted correctly
- [ ] Verify "Show Trace" displays action group steps
- [ ] Test error handling with invalid SQL

### Phase 4 Testing (Code Interpreter)
- [ ] File upload functionality works
- [ ] Upload sample CSV file successfully
- [ ] Query: "Analyze the uploaded financial data"
- [ ] Query: "Create a summary of the data with key insights"
- [ ] Query: "What trends do you see in the data?"
- [ ] Verify Code Interpreter executes Python code
- [ ] Verify analysis results are returned
- [ ] Verify "Show Trace" shows code execution
- [ ] Test with different file formats (if available)

### UI and UX Testing
- [ ] "Show Trace" button appears for agent responses
- [ ] Trace accordion expands/collapses correctly
- [ ] Trace data is formatted and readable
- [ ] Real-time trace updates during streaming
- [ ] Error messages display appropriately
- [ ] File upload progress indicators work
- [ ] WebSocket connection remains stable

### Error Handling Testing
- [ ] Invalid agent ID handling
- [ ] Network connectivity issues
- [ ] File upload failures
- [ ] SQL syntax errors
- [ ] Code Interpreter timeout scenarios
- [ ] Large file upload limits

## Troubleshooting

### Common Issues

#### 1. Agent Not Found Error
**Symptoms**: "Agent not found" error in chat
**Solution**: 
- Verify agent ID `UBXCD130UB` is correct
- Check agent is deployed and has an active alias
- Ensure agent is in the same region as deployment

#### 2. SQL Action Group Not Working
**Symptoms**: Agent doesn't execute SQL queries
**Solution**:
- Verify Lambda function ARN is correctly configured
- Check Lambda function has Bedrock invoke permissions
- Validate OpenAPI schema is uploaded correctly

#### 3. Code Interpreter File Access Issues
**Symptoms**: "Cannot access file" errors
**Solution**:
- Verify IAM role ARN is set in agent configuration
- Check S3 bucket permissions
- Ensure file was uploaded successfully

#### 4. Trace Data Not Displaying
**Symptoms**: "Show Trace" button missing or empty
**Solution**:
- Verify `enableTrace=True` in agent invocation
- Check WebSocket connection is stable
- Look for JavaScript console errors

### Debug Commands

```bash
# Check CloudFormation stack status
aws cloudformation describe-stacks --stack-name ChatbotWebsiteStack-demo --profile dev_ysshd

# View Lambda function logs
aws logs describe-log-groups --profile dev_ysshd | grep -i sql
aws logs tail /aws/lambda/SQLActionFunction-demo --profile dev_ysshd

# Check S3 bucket contents
aws s3 ls s3://demo-attachment-bucket-<suffix>/ --profile dev_ysshd --recursive

# Test Lambda function directly
aws lambda invoke --function-name SQLActionFunction-demo \
  --payload '{"actionGroup":"sql-action-group","apiPath":"/execute-query","httpMethod":"POST","parameters":[{"name":"query","value":"SELECT * FROM sales LIMIT 1"}]}' \
  --profile dev_ysshd response.json
```

## Rollback Procedures

### Emergency Rollback
If critical issues occur during demo:

```bash
# 1. Disable agent (manual)
# Go to Bedrock console and disable the agent

# 2. Revert to previous deployment (if exists)
cdk deploy --context deploymentProfile=default --profile dev_ysshd

# 3. Clear demo data
aws s3 rm s3://demo-attachment-bucket-<suffix>/demo-data/ --recursive --profile dev_ysshd
```

### Complete Cleanup
To completely remove the demo deployment:

```bash
# 1. Delete CloudFormation stack
cdk destroy --context deploymentProfile=dev_ysshd --profile dev_ysshd

# 2. Clean up S3 buckets (if needed)
aws s3 rb s3://demo-attachment-bucket-<suffix> --force --profile dev_ysshd
aws s3 rb s3://demo-website-bucket-<suffix> --force --profile dev_ysshd

# 3. Delete Bedrock Agent action groups (manual)
# Go to Bedrock console and remove SQL action group

# 4. Verify cleanup
aws cloudformation list-stacks --profile dev_ysshd | grep -i demo
```

### Partial Rollback Options

#### Rollback SQL Action Group Only
1. Go to Bedrock console
2. Edit agent `UBXCD130UB`
3. Remove `sql-action-group` from action groups
4. Prepare and deploy agent

#### Rollback Code Interpreter Only
1. Go to Bedrock console
2. Edit agent `UBXCD130UB`
3. Disable Code Interpreter
4. Remove IAM role association
5. Prepare and deploy agent

## Security Considerations

### Data Protection
- All S3 buckets use SSE-S3 encryption
- HTTPS enforced for all communications
- File access scoped to specific bucket
- No persistent data storage in Lambda functions

### Access Control
- Agent IAM role follows principle of least privilege
- S3 permissions scoped to attachment bucket only
- No write permissions for agent
- User isolation via file key prefixes

### Network Security
- CloudFront distribution with HTTPS only
- WebSocket API with authentication
- Lambda functions in VPC (if configured)
- No direct internet access for agent

## Performance Optimization

### Expected Performance
- **Agent Response Time**: 3-8 seconds for SQL queries
- **Code Interpreter**: 10-30 seconds for file analysis
- **File Upload**: <5 seconds for files under 10MB
- **Trace Display**: Real-time streaming

### Optimization Tips
- Keep uploaded files under 10MB for best performance
- Use specific SQL queries rather than broad SELECT * statements
- Monitor CloudWatch metrics for bottlenecks
- Consider Lambda provisioned concurrency for production

## Cost Estimation

### Demo Environment Daily Costs (Approximate)
- **Bedrock Agent Invocations**: $0.50-2.00
- **Lambda Executions**: $0.10-0.50
- **S3 Storage**: $0.01-0.05
- **CloudFront**: $0.05-0.20
- **API Gateway**: $0.10-0.30
- **DynamoDB**: $0.05-0.15

**Total Daily**: $0.81-3.20 (varies by usage)

### Cost Optimization
- Set S3 lifecycle policies for demo files (7-day deletion)
- Use CloudWatch log retention (5 days for demo)
- Monitor usage with AWS Cost Explorer
- Consider scheduled shutdown for non-demo periods

## Support and Maintenance

### Monitoring
- CloudWatch dashboards for key metrics
- X-Ray tracing for performance analysis
- Lambda function logs for debugging
- Bedrock API throttling alerts

### Regular Maintenance
- Update Lambda function dependencies monthly
- Review and rotate demo data quarterly
- Monitor AWS service limits and quotas
- Update CDK and dependencies regularly

### Getting Help
- Check CloudWatch logs for error details
- Use AWS Support for service-specific issues
- Review Bedrock documentation for agent configuration
- Monitor AWS service health dashboard

## Appendix

### File Locations
- **CDK Stack**: `cdk/cdk/cdk_stack.py`
- **SQL Lambda**: `cdk/lambda_functions/genai_bedrock_sql_action_fn/`
- **Agent Client**: `cdk/lambda_functions/genai_bedrock_agents_client_fn/`
- **OpenAPI Schema**: `cdk/bedrock_agent_schemas/sql-action-schema.json`
- **Demo Data**: `demo-data/financial_data.csv`
- **Setup Scripts**: `scripts/setup-demo-data.sh`

### Useful Commands
```bash
# View all stack outputs
aws cloudformation describe-stacks --stack-name ChatbotWebsiteStack-demo --profile dev_ysshd --query "Stacks[0].Outputs"

# Monitor Lambda logs in real-time
aws logs tail /aws/lambda/AgentsClientFunction-demo --follow --profile dev_ysshd

# Check agent status
aws bedrock-agent get-agent --agent-id UBXCD130UB --profile dev_ysshd

# List knowledge bases
aws bedrock-agent list-knowledge-bases --profile dev_ysshd
```

### Demo Script Examples

#### Phase 3 Demo Script
1. "Hello! I'd like to analyze our sales data."
2. "What are the total sales across all products?"
3. "Which product has the highest sales?"
4. "Show me sales data for Widget A specifically."
5. *Click "Show Trace" to demonstrate reasoning*

#### Phase 4 Demo Script
1. *Upload financial_data.csv*
2. "I've uploaded our financial data. Can you analyze it?"
3. "What trends do you see in the revenue data?"
4. "Create a summary of profit margins by region."
5. "Which region is performing best?"
6. *Click "Show Trace" to show code execution*

---

**Document Version**: 1.0  
**Last Updated**: November 2025  
**Deployment Target**: dev_ysshd AWS Profile  
**Agent ID**: UBXCD130UB  
**Knowledge Base ID**: UPMGEMLVYO