# Implementation Plan

**Existing Resources:**
- Bedrock Agent: code-generation-poc (ID: UBXCD130UB)
- Knowledge Base: code-generation-poc (ID: UPMGEMLVYO)
- Deployment: Already deployed to separate account, no resource isolation needed

- [x] 1. Perform initial deployment test
  - [x] 1.1 Create Python virtual environment
    - Create virtual environment using python3 -m venv for dependency isolation
    - Activate virtual environment
    - _Requirements: 6.1_

  - [x] 1.2 Install dependencies and test existing deployment
    - Run setup.sh to install CDK and project dependencies
    - Verify AWS CLI is configured with dev_ysshd profile
    - Test deploy to dev_ysshd profile using existing deploy.sh with profile parameter
    - Verify deployment succeeds and note CloudFormation stack outputs
    - Document current resource names and URLs for comparison
    - _Requirements: 6.1, 6.3_

  - [x] 1.3 Test existing chatbot functionality
    - Access deployed chatbot URL from CloudFormation outputs
    - Test basic chat with Bedrock Models
    - Test file upload functionality to verify S3 integration
    - Test existing Bedrock Agents if any are configured
    - Document baseline functionality before modifications
    - _Requirements: 6.1_

- [x] 2. Create SQL Action Group Lambda function
  - [x] 2.1 Implement SQL action Lambda handler
    - Create genai_bedrock_sql_action_fn.py with lambda_handler function
    - Implement get_demo_database() function to create in-memory SQLite database with sample sales table
    - Add SQL query execution logic with parameter extraction from Bedrock Agent event
    - Implement response formatting in Bedrock Agent action group response structure
    - Add error handling for invalid queries and missing parameters
    - _Requirements: 7.1, 7.2, 7.3, 7.5_

  - [x] 2.2 Create OpenAPI schema for SQL action group
    - Create sql-action-schema.json with /execute-query POST endpoint definition
    - Define request schema with query parameter
    - Define response schema with results array and row_count
    - _Requirements: 7.4_

  - [x] 2.3 Add SQL Lambda to CDK stack
    - Define sql_action_function in cdk_stack.py with Python 3.13 runtime
    - Configure Lambda with boto3_layer and lambda_insights_layer_arm64
    - Add Bedrock service principal permission for agent invocation
    - Output Lambda ARN for manual agent configuration
    - _Requirements: 7.4_

- [x] 3. Enhance Agents Client Lambda for file passing
  - [x] 3.1 Implement sessionState builder function
    - Create build_session_state_with_files() function to construct sessionState parameter
    - Build files array with name, sourceType, and s3Location.uri structure
    - Handle multiple file references in single request
    - _Requirements: 2.1, 2.2, 2.3, 2.4, 2.5_

  - [x] 3.2 Modify agent invocation to include files
    - Update invoke_agent call to accept uploaded_files parameter
    - Conditionally add sessionState to invoke_params when files are provided
    - Extract file information from request_body in process_websocket_message
    - Construct S3 URIs from attachment bucket name and file keys
    - _Requirements: 2.1, 2.4_

  - [x] 3.3 Add attachment bucket environment variable
    - Add ATTACHMENT_BUCKET_NAME to agents_client_function environment in CDK stack
    - Grant S3 read permissions to agents_client_function for attachment bucket
    - _Requirements: 2.4_

- [x] 4. Implement trace data capture and streaming
  - [x] 4.1 Enable trace in agent invocation
    - Set enableTrace=True in invoke_agent API call (already implemented)
    - _Requirements: 4.1_

  - [x] 4.2 Extract and stream trace events
    - Modify process_bedrock_agents_response to check for "trace" events in stream
    - Extract trace payload from event structure
    - Send trace data to WebSocket with type "agent_trace"
    - Include message_id, session_id, and backend_type in trace message
    - _Requirements: 4.2, 4.3, 4.4, 4.5_

  - [x] 4.3 Store trace data in conversation history
    - Add trace_data field to conversation history structure
    - Append trace events to trace_data array during streaming
    - Store trace_data in DynamoDB conversations table
    - _Requirements: 4.2, 4.3_

- [x] 5. Build frontend trace display UI
  - [x] 5.1 Add trace state management to ChatMessage component
    - Add showTrace and traceData state variables
    - Create handleToggleTrace function
    - Add useEffect to populate traceData from message.trace_data
    - _Requirements: 5.1, 5.2_

  - [x] 5.2 Create trace accordion UI component
    - Add Accordion component after reasoning section for agent messages
    - Display "Show Trace" with step count in accordion summary
    - Render trace events in scrollable container with formatted JSON
    - Style trace steps with borders and background colors
    - Show/hide based on showTrace state
    - _Requirements: 5.2, 5.3, 5.4, 5.5_

  - [x] 5.3 Handle agent_trace WebSocket messages
    - Add case for "agent_trace" in WebSocket message handler in App.js
    - Find message by message_id and append trace to trace_data array
    - Initialize trace_data array if not present
    - _Requirements: 4.4, 4.5_

- [x] 6. Create Agent IAM role for S3 access
  - [x] 6.1 Define Bedrock Agent IAM role in CDK
    - Create IAM role with bedrock.amazonaws.com service principal
    - Add s3:GetObject policy for attachment bucket
    - Add bedrock:InvokeModel policy for foundation models
    - Scope S3 permissions to attachment bucket ARN only
    - _Requirements: 3.1, 3.2, 3.3, 3.4, 3.5_

  - [x] 6.2 Output role ARN for manual agent setup
    - Add CfnOutput for BedrockAgentRoleArn
    - Include description for manual agent configuration
    - _Requirements: 3.3_

- [x] 7. Prepare demo data and configure existing resources
  - [x] 7.1 Create sample financial CSV file
    - Create demo-data/financial_data.csv with date, product, category, revenue, cost, profit, region columns
    - Include 10 rows of sample data for analysis demonstrations
    - _Requirements: 8.1_

  - [x] 7.2 Create table metadata for Knowledge Base
    - Create demo-data/table_metadata.txt with sales table schema documentation
    - Include column descriptions and sample SQL queries
    - Document products table structure for Phase 2 RAG demo
    - Upload to existing Knowledge Base: code-generation-poc (UPMGEMLVYO)
    - _Requirements: 8.2, 8.3_

  - [x] 7.3 Create demo data setup script
    - Create scripts/setup-demo-data.sh to upload sample files to S3
    - Extract attachment bucket name from CloudFormation outputs
    - Upload financial_data.csv to demo-data/ prefix in bucket
    - _Requirements: 8.4_

  - [x] 7.4 Update agent configuration references
    - Update any hardcoded agent references to use existing agent: code-generation-poc (UBXCD130UB)
    - Ensure agent alias ID is correctly referenced in frontend and backend
    - Verify agent has SQL Action Group configured
    - _Requirements: 7.1, 7.4_

- [x] 8. Add error handling and logging
  - [x] 8.1 Implement comprehensive error handling in agent invocation
    - Wrap invoke_agent calls in try-except blocks
    - Handle ValidationException, ResourceNotFoundException, AccessDeniedException, ThrottlingException
    - Return structured error objects with code, message, and details
    - Log errors with appropriate severity levels
    - _Requirements: 1.5_

  - [x] 8.2 Add error display in frontend
    - Handle error WebSocket messages with specific error codes
    - Display user-friendly error messages for AGENT_NOT_FOUND and other codes
    - Show error in chat message with red background
    - _Requirements: 1.5_

- [x] 9. Create deployment documentation
  - Create README-DEMO.md with step-by-step deployment instructions
  - Document existing agent configuration: code-generation-poc (UBXCD130UB)
  - Document existing knowledge base: code-generation-poc (UPMGEMLVYO)
  - Include agent configuration details (model, instructions, action groups)
  - Document how to enable Code Interpreter and set IAM role
  - Add testing checklist for Phase 3 and Phase 4 demos
  - Include rollback procedures
  - _Requirements: 6.1, 6.2, 6.3, 6.4, 6.5_
