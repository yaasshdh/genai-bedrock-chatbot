# Requirements Document

## Introduction

This specification defines enhancements to the existing AWS Bedrock chatbot to support a 4-phase educational demo narrative called "The New Analyst's Journey". The demo showcases the progression from baseline LLM failures to advanced AI capabilities using Knowledge Bases, Agents with Action Groups, and Code Interpreter. The implementation focuses on Phases 3 and 4, as Phases 1 and 2 are already supported by the existing chatbot infrastructure.

## Glossary

- **Bedrock Agent**: An AWS service that orchestrates LLM interactions with Knowledge Bases and executes actions through Lambda functions
- **Action Group**: A collection of API operations that a Bedrock Agent can invoke to perform tasks
- **Code Interpreter**: A Bedrock Agent capability that executes Python code to analyze data from uploaded files
- **Session State**: Contextual information passed to Bedrock Agent including file references and conversation memory
- **Trace Data**: Step-by-step reasoning information returned by Bedrock Agent showing its decision-making process
- **WebSocket API**: Real-time bidirectional communication channel between frontend and backend
- **S3 URI**: Amazon S3 resource identifier in format s3://bucket-name/key
- **IAM Role**: AWS Identity and Access Management role defining permissions for AWS services
- **CDK Stack**: AWS Cloud Development Kit infrastructure-as-code definition
- **Lambda Function**: Serverless compute function that executes backend logic

## Requirements

### Requirement 1: Agent Invocation Infrastructure

**User Story:** As a demo presenter, I want the chatbot backend to invoke Bedrock Agents so that I can demonstrate Phase 3 (Agent + Action Group) capabilities

#### Acceptance Criteria

1. WHEN the backend receives a request with selected_mode category "Bedrock Agents", THE Lambda Function SHALL invoke the bedrock-agent-runtime client with the InvokeAgent API
2. THE Lambda Function SHALL pass the agentId, agentAliasId, sessionId, and inputText parameters to the InvokeAgent API call
3. THE Lambda Function SHALL maintain sessionId across multiple invocations for conversational memory
4. THE Lambda Function SHALL handle the streaming response from InvokeAgent API
5. WHERE the Agent execution fails, THE Lambda Function SHALL return error information to the WebSocket client

### Requirement 2: Code Interpreter File Upload Integration

**User Story:** As a demo presenter, I want to pass uploaded file S3 URIs to the Bedrock Agent so that I can demonstrate Phase 4 (Agent + Code Interpreter) capabilities

#### Acceptance Criteria

1. WHEN a user uploads a file through the existing upload feature, THE System SHALL store the file in the Attachment Bucket with a unique key
2. WHEN invoking an Agent with Code Interpreter enabled, THE Lambda Function SHALL include the S3 URI in the sessionState parameter using the inputFiles structure
3. THE sessionState parameter SHALL contain a files array with objects having name, source.sourceType="S3", and source.s3Location.uri properties
4. THE Lambda Function SHALL construct the S3 URI in the format s3://bucket-name/file-key
5. WHERE multiple files are uploaded, THE Lambda Function SHALL include all file S3 URIs in the inputFiles array

### Requirement 3: Agent IAM Permissions for S3 Access

**User Story:** As a system administrator, I want the Bedrock Agent to have S3 read permissions so that Code Interpreter can access uploaded files

#### Acceptance Criteria

1. THE CDK Stack SHALL create an IAM role for the Bedrock Agent with s3:GetObject permission on the Attachment Bucket
2. THE IAM role SHALL be scoped to allow access only to objects in the Attachment Bucket
3. THE Bedrock Agent configuration SHALL reference the IAM role ARN
4. THE IAM role SHALL include the bedrock.amazonaws.com service principal in its trust policy
5. WHERE the Agent attempts to access files outside the Attachment Bucket, THE System SHALL deny the request

### Requirement 4: Trace Data Capture and Transmission

**User Story:** As a demo presenter, I want to capture and display the Agent's reasoning trace so that I can show the step-by-step decision-making process

#### Acceptance Criteria

1. WHEN invoking the Bedrock Agent, THE Lambda Function SHALL set the enableTrace parameter to true
2. THE Lambda Function SHALL extract trace events from the streaming response where event type is "trace"
3. THE Lambda Function SHALL send trace data to the WebSocket client with message type "agent_trace"
4. THE trace data message SHALL include the message_id, session_id, and trace payload
5. THE Lambda Function SHALL send trace events in real-time as they are received from the Agent stream

### Requirement 5: Frontend Trace Display UI

**User Story:** As a demo presenter, I want a "Show Trace" button in the UI so that I can toggle the display of Agent reasoning steps

#### Acceptance Criteria

1. THE Frontend SHALL display a "Show Trace" button adjacent to each Agent response message
2. WHEN the user clicks "Show Trace", THE Frontend SHALL display the collected trace data in an expandable panel
3. THE trace panel SHALL show each reasoning step with timestamps and action details
4. THE Frontend SHALL format trace data as readable JSON or structured text
5. WHEN no trace data is available, THE "Show Trace" button SHALL be disabled or hidden

### Requirement 6: Deployment Isolation for Demo Environment

**User Story:** As a developer, I want to deploy the demo to a separate AWS profile without resource conflicts so that the demo environment is isolated from existing deployments

#### Acceptance Criteria

1. THE CDK deployment script SHALL accept an AWS profile parameter for deployment target
2. THE CDK Stack SHALL use unique resource names with a configurable suffix to prevent naming conflicts
3. THE deployment SHALL target the AWS profile "dev_ysshd" when specified
4. WHERE resources with the same name exist, THE deployment SHALL fail with a clear error message
5. THE CDK Stack SHALL output the unique CloudFront URL and WebSocket endpoint for the demo environment

### Requirement 7: SQL Query Execution Action Group

**User Story:** As a demo presenter, I want an Action Group that executes SQL queries so that I can demonstrate Phase 3 capabilities with database interaction

#### Acceptance Criteria

1. THE System SHALL include a Lambda Function that accepts SQL query strings as input
2. THE Lambda Function SHALL execute the SQL query against a demo database or data source
3. THE Lambda Function SHALL return query results in JSON format to the Bedrock Agent
4. THE Action Group SHALL be configured in the Bedrock Agent with the Lambda Function ARN
5. WHERE the SQL query is invalid or fails, THE Lambda Function SHALL return an error message to the Agent

### Requirement 8: Demo Data Preparation

**User Story:** As a demo presenter, I want sample data and files prepared so that I can execute the 4-phase demo without manual setup

#### Acceptance Criteria

1. THE System SHALL include a sample CSV file with financial data for Code Interpreter demonstration
2. THE System SHALL include table metadata in the Knowledge Base for Phase 2 RAG demonstration
3. THE demo database SHALL contain sample tables with realistic data for SQL query demonstration
4. THE deployment script SHALL automatically upload sample files to the Attachment Bucket
5. THE deployment script SHALL configure the Knowledge Base with table metadata documents
