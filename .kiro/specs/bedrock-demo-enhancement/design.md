# Design Document

## Overview

This design document outlines the technical implementation for enhancing the existing AWS Bedrock chatbot to support a 4-phase educational demo. The focus is on implementing Phase 3 (Agent + Action Group for SQL execution) and Phase 4 (Agent + Code Interpreter for file analysis), while ensuring deployment isolation to the dev_ysshd AWS profile without resource conflicts.

The existing chatbot already has infrastructure for Bedrock Agents (Phase 3 foundation) and file uploads (Phase 4 foundation). This design extends these capabilities with:
- Enhanced Agent invocation with sessionState for file passing
- Trace data capture and display
- SQL Action Group Lambda function
- Demo-specific deployment configuration
- Frontend UI for trace visualization

## Architecture

### High-Level Component Diagram

```
┌─────────────────────────────────────────────────────────────────┐
│                         Frontend (React)                         │
│  ┌──────────────┐  ┌──────────────┐  ┌──────────────────────┐  │
│  │ File Upload  │  │ Chat Message │  │ Show Trace Button    │  │
│  │ Component    │  │ Component    │  │ (New)                │  │
│  └──────────────┘  └──────────────┘  └──────────────────────┘  │
└─────────────────────────────────────────────────────────────────┘
                              │
                              │ WebSocket
                              ▼
┌─────────────────────────────────────────────────────────────────┐
│                    API Gateway (WebSocket)                       │
└─────────────────────────────────────────────────────────────────┘
                              │
                              ▼
┌─────────────────────────────────────────────────────────────────┐
│                    Router Lambda Function                        │
└─────────────────────────────────────────────────────────────────┘
                              │
                              ▼
┌─────────────────────────────────────────────────────────────────┐
│              Agents Client Lambda (Enhanced)                     │
│  • Invoke Agent with sessionState                                │
│  • Pass S3 file URIs for Code Interpreter                       │
│  • Capture and stream trace data                                │
└─────────────────────────────────────────────────────────────────┘
                              │
                              ▼
┌─────────────────────────────────────────────────────────────────┐
│                    Bedrock Agent Runtime                         │
│  ┌──────────────────────┐  ┌──────────────────────────────┐    │
│  │ SQL Action Group     │  │ Code Interpreter             │    │
│  │ (Phase 3)            │  │ (Phase 4)                    │    │
│  └──────────────────────┘  └──────────────────────────────┘    │
└─────────────────────────────────────────────────────────────────┘
         │                              │
         ▼                              ▼
┌──────────────────┐          ┌──────────────────┐
│ SQL Action       │          │ S3 Attachment    │
│ Lambda           │          │ Bucket           │
│ (New)            │          │ (Existing)       │
└──────────────────┘          └──────────────────┘
```


### Data Flow

#### Phase 3: Agent + Action Group (SQL Execution)

1. User sends SQL-related query via WebSocket
2. Router Lambda routes to Agents Client Lambda
3. Agents Client invokes Bedrock Agent with `enableTrace=true`
4. Agent determines SQL query needed, invokes SQL Action Group Lambda
5. SQL Action Lambda executes query against demo database
6. Results flow back through Agent to Agents Client Lambda
7. Agents Client streams response + trace data to frontend via WebSocket
8. Frontend displays response and "Show Trace" button

#### Phase 4: Agent + Code Interpreter (File Analysis)

1. User uploads CSV file via existing upload component
2. File stored in S3 Attachment Bucket with unique key
3. User sends analysis query via WebSocket
4. Agents Client Lambda constructs sessionState with inputFiles:
   ```json
   {
     "sessionState": {
       "files": [{
         "name": "financial_data.csv",
         "source": {
           "sourceType": "S3",
           "s3Location": {
             "uri": "s3://attachment-bucket/user-id/file-key"
           }
         }
       }]
     }
   }
   ```
5. Agent with Code Interpreter enabled accesses file from S3
6. Agent executes Python code to analyze data
7. Results + trace streamed back to frontend
8. Frontend displays analysis and trace

## Components and Interfaces

### 1. Enhanced Agents Client Lambda Function

**File**: `cdk/lambda_functions/genai_bedrock_agents_client_fn/genai_bedrock_agents_client_fn.py`

**Enhancements**:

```python
# New function to construct sessionState with file references
def build_session_state_with_files(uploaded_files):
    """
    Constructs sessionState parameter for InvokeAgent with file references.
    
    Args:
        uploaded_files: List of dicts with 'name' and 's3_uri' keys
        
    Returns:
        dict: sessionState structure for InvokeAgent API
    """
    if not uploaded_files:
        return {}
    
    files = []
    for file in uploaded_files:
        files.append({
            "name": file["name"],
            "source": {
                "sourceType": "S3",
                "s3Location": {
                    "uri": file["s3_uri"]
                }
            }
        })
    
    return {
        "sessionState": {
            "files": files
        }
    }

# Enhanced invoke_agent call
def invoke_agent_with_files(agent_id, agent_alias_id, session_id, prompt, uploaded_files=None):
    """
    Invokes Bedrock Agent with optional file references for Code Interpreter.
    """
    invoke_params = {
        "agentAliasId": agent_alias_id,
        "agentId": agent_id,
        "enableTrace": True,  # Always enable for demo
        "endSession": False,
        "inputText": prompt,
        "sessionId": session_id
    }
    
    # Add sessionState if files are provided
    if uploaded_files:
        session_state = build_session_state_with_files(uploaded_files)
        invoke_params.update(session_state)
    
    response = bedrock_agent_runtime.invoke_agent(**invoke_params)
    return response
```

**Trace Handling**:

```python
def process_bedrock_agents_response_with_trace(
    response_stream,
    message_id,
    connection_id,
    backend_type,
    selected_model_id,
    session_id,
    chat_title,
    new_conversation
):
    """
    Enhanced version that captures and sends trace data.
    """
    result_text = ""
    counter = 0
    trace_data = []
    
    for event in response_stream:
        if "chunk" in event:
            # Existing chunk handling
            chunk = event["chunk"]
            content_chunk = chunk["bytes"].decode("utf-8")
            # ... send content_block_delta ...
            result_text += content_chunk
            
        elif "trace" in event:
            # NEW: Capture trace events
            trace_event = event["trace"]
            trace_data.append(trace_event)
            
            # Send trace to frontend in real-time
            commons.send_websocket_message(
                logger,
                apigateway_management_api,
                connection_id,
                {
                    "type": "agent_trace",
                    "message_id": message_id,
                    "session_id": session_id,
                    "trace": trace_event,
                    "backend_type": backend_type
                }
            )
    
    return result_text, trace_data
```


### 2. SQL Action Group Lambda Function

**New File**: `cdk/lambda_functions/genai_bedrock_sql_action_fn/genai_bedrock_sql_action_fn.py`

**Purpose**: Execute SQL queries for Phase 3 demo

**Implementation**:

```python
import json
import boto3
import sqlite3
from aws_lambda_powertools import Logger

logger = Logger(service="SQLActionGroup")

# For demo purposes, use SQLite in-memory database
# In production, this would connect to RDS/Aurora
def get_demo_database():
    """Creates and returns demo database with sample data."""
    conn = sqlite3.connect(':memory:')
    cursor = conn.cursor()
    
    # Create sample tables
    cursor.execute('''
        CREATE TABLE sales (
            id INTEGER PRIMARY KEY,
            product TEXT,
            amount DECIMAL(10,2),
            date TEXT
        )
    ''')
    
    # Insert sample data
    sample_data = [
        (1, 'Widget A', 1500.00, '2024-01-15'),
        (2, 'Widget B', 2300.00, '2024-01-16'),
        (3, 'Widget A', 1800.00, '2024-01-17')
    ]
    cursor.executemany('INSERT INTO sales VALUES (?,?,?,?)', sample_data)
    conn.commit()
    
    return conn

def lambda_handler(event, context):
    """
    Handles SQL query execution requests from Bedrock Agent.
    
    Expected event structure from Agent:
    {
        "actionGroup": "sql-action-group",
        "apiPath": "/execute-query",
        "httpMethod": "POST",
        "parameters": [
            {"name": "query", "value": "SELECT * FROM sales"}
        ]
    }
    """
    logger.info("SQL Action invoked", extra={"event": event})
    
    try:
        # Extract SQL query from parameters
        parameters = event.get('parameters', [])
        query = next((p['value'] for p in parameters if p['name'] == 'query'), None)
        
        if not query:
            return {
                "messageVersion": "1.0",
                "response": {
                    "actionGroup": event['actionGroup'],
                    "apiPath": event['apiPath'],
                    "httpMethod": event['httpMethod'],
                    "httpStatusCode": 400,
                    "responseBody": {
                        "application/json": {
                            "body": json.dumps({"error": "No query provided"})
                        }
                    }
                }
            }
        
        # Execute query
        conn = get_demo_database()
        cursor = conn.cursor()
        cursor.execute(query)
        
        # Fetch results
        columns = [description[0] for description in cursor.description]
        rows = cursor.fetchall()
        
        results = [dict(zip(columns, row)) for row in rows]
        
        conn.close()
        
        # Return results to Agent
        return {
            "messageVersion": "1.0",
            "response": {
                "actionGroup": event['actionGroup'],
                "apiPath": event['apiPath'],
                "httpMethod": event['httpMethod'],
                "httpStatusCode": 200,
                "responseBody": {
                    "application/json": {
                        "body": json.dumps({
                            "results": results,
                            "row_count": len(results)
                        })
                    }
                }
            }
        }
        
    except Exception as e:
        logger.exception("Error executing SQL query")
        return {
            "messageVersion": "1.0",
            "response": {
                "actionGroup": event['actionGroup'],
                "apiPath": event['apiPath'],
                "httpMethod": event['httpMethod'],
                "httpStatusCode": 500,
                "responseBody": {
                    "application/json": {
                        "body": json.dumps({"error": str(e)})
                    }
                }
            }
        }
```

**OpenAPI Schema for Action Group**:

**New File**: `cdk/bedrock_agent_schemas/sql-action-schema.json`

```json
{
  "openapi": "3.0.0",
  "info": {
    "title": "SQL Query Execution API",
    "version": "1.0.0",
    "description": "API for executing SQL queries against demo database"
  },
  "paths": {
    "/execute-query": {
      "post": {
        "summary": "Execute a SQL query",
        "description": "Executes a SQL SELECT query and returns results",
        "operationId": "executeQuery",
        "requestBody": {
          "required": true,
          "content": {
            "application/json": {
              "schema": {
                "type": "object",
                "properties": {
                  "query": {
                    "type": "string",
                    "description": "SQL SELECT query to execute"
                  }
                },
                "required": ["query"]
              }
            }
          }
        },
        "responses": {
          "200": {
            "description": "Query executed successfully",
            "content": {
              "application/json": {
                "schema": {
                  "type": "object",
                  "properties": {
                    "results": {
                      "type": "array",
                      "items": {
                        "type": "object"
                      }
                    },
                    "row_count": {
                      "type": "integer"
                    }
                  }
                }
              }
            }
          }
        }
      }
    }
  }
}
```


### 3. Frontend Trace Display Component

**Enhanced File**: `cdk/react-chatbot/src/components/ChatMessage.js`

**New State and Handler**:

```javascript
const [showTrace, setShowTrace] = useState(false);
const [traceData, setTraceData] = useState([]);

// Add to message processing
useEffect(() => {
  if (message.trace_data) {
    setTraceData(message.trace_data);
  }
}, [message.trace_data]);

const handleToggleTrace = () => {
  setShowTrace(!showTrace);
};
```

**New UI Component**:

```javascript
// Add after the reasoning accordion
{message?.role?.toLowerCase() === "assistant" && 
 traceData && traceData.length > 0 && (
  <Accordion
    expanded={showTrace}
    onChange={handleToggleTrace}
    sx={{
      mb: 2,
      backgroundColor: reactThemeMode === "dark" ? "#1a1a2e" : "#e8f4f8",
      "&:before": { display: "none" }
    }}
  >
    <AccordionSummary
      expandIcon={<ExpandMoreIcon />}
      aria-controls="trace-content"
      id="trace-panel-header"
    >
      <Typography variant="subtitle1">
        🔍 Show Agent Trace ({traceData.length} steps)
      </Typography>
    </AccordionSummary>
    <AccordionDetails>
      <Box sx={{ maxHeight: '400px', overflowY: 'auto' }}>
        {traceData.map((trace, index) => (
          <Box 
            key={index} 
            sx={{ 
              mb: 2, 
              p: 2, 
              backgroundColor: reactThemeMode === "dark" ? "#2a2a3e" : "#f5f5f5",
              borderRadius: 1,
              borderLeft: '4px solid',
              borderLeftColor: 'primary.main'
            }}
          >
            <Typography variant="caption" color="text.secondary">
              Step {index + 1}
            </Typography>
            <Typography 
              variant="body2" 
              component="pre" 
              sx={{ 
                whiteSpace: 'pre-wrap', 
                fontFamily: 'monospace',
                fontSize: '0.85rem',
                mt: 1
              }}
            >
              {JSON.stringify(trace, null, 2)}
            </Typography>
          </Box>
        ))}
      </Box>
    </AccordionDetails>
  </Accordion>
)}
```

**WebSocket Message Handler Enhancement**:

**File**: `cdk/react-chatbot/src/App.js`

```javascript
// Add to WebSocket message handler
case 'agent_trace':
  setMessages(prevMessages => {
    const updatedMessages = [...prevMessages];
    const messageIndex = updatedMessages.findIndex(
      m => m.message_id === data.message_id
    );
    
    if (messageIndex !== -1) {
      if (!updatedMessages[messageIndex].trace_data) {
        updatedMessages[messageIndex].trace_data = [];
      }
      updatedMessages[messageIndex].trace_data.push(data.trace);
    }
    
    return updatedMessages;
  });
  break;
```

### 4. CDK Stack Enhancements

**File**: `cdk/cdk/cdk_stack.py`

**New SQL Action Lambda**:

```python
# Create SQL Action Lambda
sql_action_function = _lambda.Function(
    self,
    "SQLActionFunction" + FUNCTION_NAME_SUFFIX,
    runtime=_lambda.Runtime.PYTHON_3_13,
    handler="genai_bedrock_sql_action_fn.lambda_handler",
    code=_lambda.Code.from_asset(
        "./lambda_functions/genai_bedrock_sql_action_fn/"
    ),
    timeout=Duration.seconds(30),
    architecture=_lambda.Architecture.ARM_64,
    tracing=_lambda.Tracing.ACTIVE,
    memory_size=512,
    layers=[boto3_layer, lambda_insights_layer_arm64],
    log_retention=logs.RetentionDays.FIVE_DAYS,
    environment={
        "POWERTOOLS_SERVICE_NAME": "SQL_ACTION_SERVICE"
    }
)

# Grant Bedrock Agent permission to invoke
sql_action_function.add_permission(
    "AllowBedrockAgent",
    principal=iam.ServicePrincipal("bedrock.amazonaws.com"),
    source_arn=f"arn:aws:bedrock:{region}:{self.account}:agent/*"
)
```

**Enhanced Agents Client Lambda Environment**:

```python
# Add to agents_client_function environment
environment={
    # ... existing vars ...
    "ATTACHMENT_BUCKET_NAME": attachment_bucket.bucket_name,
    "SQL_ACTION_LAMBDA_ARN": sql_action_function.function_arn
}

# Grant S3 read access for file URI construction
attachment_bucket.grant_read(agents_client_function)
```

**Agent IAM Role for S3 Access**:

```python
# Create IAM role for Bedrock Agent
agent_role = iam.Role(
    self,
    "BedrockAgentRole",
    assumed_by=iam.ServicePrincipal("bedrock.amazonaws.com"),
    description="Role for Bedrock Agent to access S3 files"
)

# Grant S3 read access to attachment bucket
agent_role.add_to_policy(
    iam.PolicyStatement(
        effect=iam.Effect.ALLOW,
        actions=["s3:GetObject"],
        resources=[f"{attachment_bucket.bucket_arn}/*"]
    )
)

# Grant Bedrock model access
agent_role.add_to_policy(
    iam.PolicyStatement(
        effect=iam.Effect.ALLOW,
        actions=["bedrock:InvokeModel"],
        resources=[f"arn:aws:bedrock:{region}::foundation-model/*"]
    )
)

# Output role ARN for manual agent creation
CfnOutput(
    self,
    "BedrockAgentRoleArn",
    value=agent_role.role_arn,
    description="IAM Role ARN for Bedrock Agent"
)
```


### 5. Deployment Configuration for Isolation

**Enhanced File**: `cdk/cdk/cdk_constants.py`

```python
# Add deployment profile configuration
DEPLOYMENT_PROFILES = {
    "default": {
        "stack_suffix": "",
        "resource_prefix": ""
    },
    "dev_ysshd": {
        "stack_suffix": "-demo",
        "resource_prefix": "demo-"
    }
}

def get_deployment_config(profile="default"):
    """Returns deployment configuration for specified profile."""
    return DEPLOYMENT_PROFILES.get(profile, DEPLOYMENT_PROFILES["default"])
```

**Enhanced File**: `cdk/app.py`

```python
#!/usr/bin/env python3
import os
import aws_cdk as cdk
from cdk.cdk_stack import ChatbotWebsiteStack
from cdk.cdk_constants import get_deployment_config

app = cdk.App()

# Get deployment profile from context or environment
deployment_profile = app.node.try_get_context("deploymentProfile") or \
                    os.environ.get("DEPLOYMENT_PROFILE", "default")

config = get_deployment_config(deployment_profile)

# Create stack with profile-specific naming
stack_name = f"ChatbotWebsiteStack{config['stack_suffix']}"

ChatbotWebsiteStack(
    app, 
    stack_name,
    deployment_config=config,
    env=cdk.Environment(
        account=os.getenv('CDK_DEFAULT_ACCOUNT'),
        region=os.getenv('CDK_DEFAULT_REGION')
    )
)

app.synth()
```

**Enhanced Deployment Script**: `deploy-demo.sh`

```bash
#!/bin/bash

# Demo deployment script for dev_ysshd profile
set -e

PROFILE="dev_ysshd"
DEPLOYMENT_PROFILE="dev_ysshd"

echo "Deploying demo environment to profile: $PROFILE"

# Set AWS profile
export AWS_PROFILE=$PROFILE
export DEPLOYMENT_PROFILE=$DEPLOYMENT_PROFILE

# Bootstrap CDK if needed
echo "Checking CDK bootstrap..."
cdk bootstrap --profile $PROFILE

# Deploy with demo context
echo "Deploying stack..."
cdk deploy \
  --profile $PROFILE \
  --context deploymentProfile=$DEPLOYMENT_PROFILE \
  --require-approval never \
  --all

echo "Demo deployment complete!"
echo "Check CloudFormation outputs for URLs"
```

## Data Models

### Message Structure with Trace Data

```typescript
interface ChatMessage {
  role: 'user' | 'assistant';
  content: string | ContentBlock[];
  timestamp: string;
  message_id: string;
  model?: string;
  trace_data?: TraceEvent[];  // NEW
  isStreaming?: boolean;
  responseTime?: number;
}

interface TraceEvent {
  trace: {
    orchestrationTrace?: {
      modelInvocationInput?: object;
      modelInvocationOutput?: object;
      observation?: {
        actionGroupInvocationOutput?: object;
        codeInterpreterInvocationOutput?: object;
        knowledgeBaseLookupOutput?: object;
      };
      rationale?: {
        text: string;
        traceId: string;
      };
    };
  };
}

interface ContentBlock {
  text?: string;
  image?: {
    s3source: {
      s3key: string;
    };
  };
  document?: {
    s3source: {
      s3key: string;
    };
  };
}
```

### WebSocket Message Types

```typescript
// New message type for trace data
interface AgentTraceMessage {
  type: 'agent_trace';
  message_id: string;
  session_id: string;
  trace: TraceEvent;
  backend_type: string;
}

// Enhanced request with file references
interface AgentInvokeRequest {
  type: 'message';
  prompt: string;
  session_id: string;
  selected_mode: {
    category: 'Bedrock Agents';
    agentId: string;
    agentAliasId: string;
  };
  uploaded_files?: Array<{
    name: string;
    s3_uri: string;
  }>;
}
```

### DynamoDB Schema Enhancement

**Table**: `conversations_table`

```python
# Add new attribute for storing trace data
{
  "session_id": "string",  # Partition key
  "user_id": "string",
  "title": "string",
  "last_modified_date": "number",
  "category": "string",
  "conversation_history": "string",  # JSON
  "trace_history": "string",  # NEW: JSON array of trace events
  "selected_agent_id": "string",
  "selected_agent_alias_id": "string"
}
```

## Error Handling

### Lambda Function Error Handling

```python
def invoke_agent_with_error_handling(agent_id, agent_alias_id, session_id, prompt, files=None):
    """Invokes agent with comprehensive error handling."""
    try:
        response = invoke_agent_with_files(
            agent_id, agent_alias_id, session_id, prompt, files
        )
        return response, None
        
    except bedrock_agent_runtime.exceptions.ValidationException as e:
        logger.error(f"Validation error: {str(e)}")
        return None, {
            "code": "VALIDATION_ERROR",
            "message": "Invalid request parameters",
            "details": str(e)
        }
        
    except bedrock_agent_runtime.exceptions.ResourceNotFoundException as e:
        logger.error(f"Agent not found: {str(e)}")
        return None, {
            "code": "AGENT_NOT_FOUND",
            "message": "Bedrock Agent not found",
            "details": str(e)
        }
        
    except bedrock_agent_runtime.exceptions.AccessDeniedException as e:
        logger.error(f"Access denied: {str(e)}")
        return None, {
            "code": "ACCESS_DENIED",
            "message": "Insufficient permissions to invoke agent",
            "details": str(e)
        }
        
    except bedrock_agent_runtime.exceptions.ThrottlingException as e:
        logger.warn(f"Throttled: {str(e)}")
        return None, {
            "code": "THROTTLED",
            "message": "Request throttled, please retry",
            "details": str(e)
        }
        
    except Exception as e:
        logger.exception("Unexpected error invoking agent")
        return None, {
            "code": "INTERNAL_ERROR",
            "message": "Internal error occurred",
            "details": str(e)
        }
```

### Frontend Error Display

```javascript
// Handle agent errors in WebSocket message handler
case 'error':
  if (data.code === 'AGENT_NOT_FOUND') {
    // Show user-friendly message
    setMessages(prev => [...prev, {
      role: 'assistant',
      content: 'The selected agent is not available. Please check agent configuration.',
      timestamp: new Date().toISOString(),
      message_id: data.message_id,
      raw_message: { error: data.error }
    }]);
  }
  break;
```

## Testing Strategy

### Unit Tests

**Test File**: `tests/test_sql_action_lambda.py`

```python
import pytest
import json
from lambda_functions.genai_bedrock_sql_action_fn import genai_bedrock_sql_action_fn

def test_execute_query_success():
    """Test successful SQL query execution."""
    event = {
        "actionGroup": "sql-action-group",
        "apiPath": "/execute-query",
        "httpMethod": "POST",
        "parameters": [
            {"name": "query", "value": "SELECT * FROM sales"}
        ]
    }
    
    response = genai_bedrock_sql_action_fn.lambda_handler(event, None)
    
    assert response["response"]["httpStatusCode"] == 200
    body = json.loads(response["response"]["responseBody"]["application/json"]["body"])
    assert "results" in body
    assert body["row_count"] > 0

def test_execute_query_missing_parameter():
    """Test error handling for missing query parameter."""
    event = {
        "actionGroup": "sql-action-group",
        "apiPath": "/execute-query",
        "httpMethod": "POST",
        "parameters": []
    }
    
    response = genai_bedrock_sql_action_fn.lambda_handler(event, None)
    
    assert response["response"]["httpStatusCode"] == 400
```


### Integration Tests

**Test File**: `tests/test_agent_invocation.py`

```python
import pytest
import boto3
from moto import mock_s3

@mock_s3
def test_agent_invocation_with_files():
    """Test agent invocation with file references."""
    # Setup mock S3
    s3 = boto3.client('s3', region_name='us-east-1')
    bucket_name = 'test-attachment-bucket'
    s3.create_bucket(Bucket=bucket_name)
    
    # Upload test file
    s3.put_object(
        Bucket=bucket_name,
        Key='test-user/financial_data.csv',
        Body=b'product,amount\nWidget A,1500\nWidget B,2300'
    )
    
    # Test file URI construction
    from lambda_functions.genai_bedrock_agents_client_fn import genai_bedrock_agents_client_fn
    
    uploaded_files = [{
        "name": "financial_data.csv",
        "s3_uri": f"s3://{bucket_name}/test-user/financial_data.csv"
    }]
    
    session_state = genai_bedrock_agents_client_fn.build_session_state_with_files(uploaded_files)
    
    assert "sessionState" in session_state
    assert "files" in session_state["sessionState"]
    assert len(session_state["sessionState"]["files"]) == 1
    assert session_state["sessionState"]["files"][0]["source"]["sourceType"] == "S3"
```

### Manual Testing Checklist

**Phase 3 Testing (SQL Action Group)**:
1. ✓ Deploy agent with SQL action group
2. ✓ Send query: "What are the total sales by product?"
3. ✓ Verify agent invokes SQL action lambda
4. ✓ Verify results returned correctly
5. ✓ Verify trace shows action group invocation
6. ✓ Click "Show Trace" button
7. ✓ Verify trace displays reasoning steps

**Phase 4 Testing (Code Interpreter)**:
1. ✓ Upload sample CSV file
2. ✓ Verify file stored in S3 with correct key
3. ✓ Send query: "Analyze the financial data and create a summary"
4. ✓ Verify agent receives file S3 URI
5. ✓ Verify Code Interpreter executes Python code
6. ✓ Verify analysis results returned
7. ✓ Verify trace shows code execution steps
8. ✓ Click "Show Trace" button
9. ✓ Verify trace displays code and outputs

**Deployment Isolation Testing**:
1. ✓ Deploy to dev_ysshd profile
2. ✓ Verify stack name includes "-demo" suffix
3. ✓ Verify resources have "demo-" prefix
4. ✓ Verify no conflicts with existing deployment
5. ✓ Verify separate CloudFront URL generated
6. ✓ Verify separate WebSocket endpoint

## Demo Data Preparation

### Sample CSV File

**File**: `demo-data/financial_data.csv`

```csv
date,product,category,revenue,cost,profit,region
2024-01-01,Widget A,Electronics,15000,8000,7000,North
2024-01-01,Widget B,Electronics,23000,12000,11000,South
2024-01-02,Widget A,Electronics,18000,8500,9500,East
2024-01-02,Widget C,Home,12000,6000,6000,West
2024-01-03,Widget B,Electronics,25000,13000,12000,North
2024-01-03,Widget D,Home,8000,4000,4000,South
2024-01-04,Widget A,Electronics,16000,8200,7800,East
2024-01-04,Widget C,Home,14000,7000,7000,West
2024-01-05,Widget B,Electronics,27000,14000,13000,North
2024-01-05,Widget D,Home,9000,4500,4500,South
```

### Knowledge Base Metadata

**File**: `demo-data/table_metadata.txt`

```
Database Schema Documentation

Table: sales
Description: Contains sales transaction data
Columns:
- id (INTEGER): Primary key, unique identifier for each sale
- product (TEXT): Product name
- amount (DECIMAL): Sale amount in USD
- date (TEXT): Sale date in YYYY-MM-DD format

Sample Queries:
1. Get total sales: SELECT SUM(amount) FROM sales
2. Get sales by product: SELECT product, SUM(amount) FROM sales GROUP BY product
3. Get recent sales: SELECT * FROM sales ORDER BY date DESC LIMIT 10

Table: products
Description: Product catalog information
Columns:
- product_id (INTEGER): Primary key
- product_name (TEXT): Product name
- category (TEXT): Product category
- price (DECIMAL): Unit price

Usage Notes:
- Join sales and products on product name for detailed analysis
- All amounts are in USD
- Dates are stored as TEXT in ISO format
```

### Deployment Script for Demo Data

**File**: `scripts/setup-demo-data.sh`

```bash
#!/bin/bash

set -e

PROFILE="dev_ysshd"
STACK_NAME="ChatbotWebsiteStack-demo"

echo "Setting up demo data..."

# Get bucket names from CloudFormation outputs
ATTACHMENT_BUCKET=$(aws cloudformation describe-stacks \
  --stack-name $STACK_NAME \
  --profile $PROFILE \
  --query "Stacks[0].Outputs[?OutputKey=='AttachmentBucketName'].OutputValue" \
  --output text)

echo "Attachment bucket: $ATTACHMENT_BUCKET"

# Upload sample CSV
echo "Uploading sample financial data..."
aws s3 cp demo-data/financial_data.csv \
  s3://$ATTACHMENT_BUCKET/demo-data/financial_data.csv \
  --profile $PROFILE

echo "Demo data setup complete!"
echo "Sample file available at: s3://$ATTACHMENT_BUCKET/demo-data/financial_data.csv"
```

## Security Considerations

### IAM Permissions

1. **Principle of Least Privilege**: Agent role only has GetObject on attachment bucket
2. **Resource Scoping**: S3 permissions scoped to specific bucket ARN
3. **Service Principal**: Trust policy limited to bedrock.amazonaws.com
4. **No Write Access**: Agent cannot modify or delete files

### Data Protection

1. **S3 Encryption**: Attachment bucket uses SSE-S3 encryption
2. **HTTPS Only**: Enforce SSL for all S3 operations
3. **Temporary Access**: Files can have lifecycle policies for auto-deletion
4. **User Isolation**: File keys include user ID for separation

### Code Interpreter Safety

1. **Sandboxed Execution**: Code Interpreter runs in isolated environment
2. **No Network Access**: Cannot make external API calls
3. **Resource Limits**: CPU and memory limits enforced by Bedrock
4. **Read-Only S3**: Can only read files, not write

## Performance Considerations

### Lambda Optimization

1. **Memory Allocation**: 
   - Agents Client: 1024 MB (handles streaming)
   - SQL Action: 512 MB (lightweight queries)
   
2. **Timeout Settings**:
   - Agents Client: 900 seconds (15 min for long analyses)
   - SQL Action: 30 seconds (quick queries)

3. **Cold Start Mitigation**:
   - Use ARM64 architecture for faster cold starts
   - Keep dependencies minimal
   - Use Lambda layers for shared code

### Streaming Optimization

1. **Real-time Trace**: Send trace events as they arrive
2. **Chunked Responses**: Stream content in small chunks
3. **WebSocket Keep-Alive**: Maintain connection during long operations

### Cost Optimization

1. **Demo Environment**: Use smaller Lambda memory sizes
2. **S3 Lifecycle**: Auto-delete demo files after 7 days
3. **DynamoDB On-Demand**: Pay per request for demo usage
4. **CloudWatch Logs**: 5-day retention for demo logs

## Deployment Steps

### Prerequisites

1. AWS CLI configured with dev_ysshd profile
2. CDK v2 installed
3. Node.js 18+ and Python 3.13+
4. Bedrock model access enabled in account

### Step-by-Step Deployment

```bash
# 1. Clone repository
git clone <repo-url>
cd genai-bedrock-chatbot

# 2. Install dependencies
./setup.sh

# 3. Deploy demo stack
./deploy-demo.sh

# 4. Setup demo data
./scripts/setup-demo-data.sh

# 5. Create Bedrock Agent (manual step)
# - Go to Bedrock console
# - Create agent with SQL action group
# - Use SQL Action Lambda ARN from outputs
# - Enable Code Interpreter
# - Use Agent Role ARN from outputs
# - Note agent ID and alias ID

# 6. Update agent configuration in DynamoDB
# (This allows the agent to appear in the UI dropdown)
```

### Manual Agent Configuration

Since Bedrock Agents cannot be fully automated via CDK, follow these steps:

1. **Create Agent**:
   - Name: "Demo SQL and Analysis Agent"
   - Model: Claude 3.5 Sonnet
   - Instructions: "You are a helpful analyst. Use SQL queries to answer questions about sales data. Use Code Interpreter to analyze uploaded files."

2. **Add SQL Action Group**:
   - Name: "sql-action-group"
   - Lambda: Use SQL Action Lambda ARN from stack outputs
   - Schema: Upload sql-action-schema.json

3. **Enable Code Interpreter**:
   - Toggle "Code Interpreter" to enabled
   - No additional configuration needed

4. **Set IAM Role**:
   - Use Agent Role ARN from stack outputs
   - This grants S3 access for Code Interpreter

5. **Create Alias**:
   - Name: "demo"
   - Prepare and deploy agent

6. **Test Agent**:
   - Use Bedrock console test interface
   - Verify SQL queries work
   - Upload test CSV and verify analysis works

## Monitoring and Debugging

### CloudWatch Logs

```python
# Enhanced logging in Lambda functions
logger.info("Agent invocation started", extra={
    "agent_id": agent_id,
    "session_id": session_id,
    "has_files": bool(uploaded_files)
})

logger.info("Trace event received", extra={
    "trace_type": trace_event.get("trace", {}).keys(),
    "message_id": message_id
})
```

### X-Ray Tracing

All Lambda functions have tracing enabled:
- View service map in X-Ray console
- Identify bottlenecks in agent invocation
- Track S3 access patterns

### Metrics

Key metrics to monitor:
- Lambda invocation count and duration
- WebSocket connection count
- S3 GetObject requests
- Bedrock API throttling errors

## Rollback Plan

If deployment fails or issues occur:

```bash
# 1. Delete demo stack
cdk destroy --profile dev_ysshd --context deploymentProfile=dev_ysshd

# 2. Clean up S3 buckets (if needed)
aws s3 rb s3://demo-attachment-bucket --force --profile dev_ysshd

# 3. Delete Bedrock Agent (manual)
# Go to Bedrock console and delete agent

# 4. Verify no resources remain
aws cloudformation list-stacks --profile dev_ysshd | grep demo
```

## Future Enhancements

1. **Automated Agent Creation**: Use Bedrock Agent APIs when available in CDK
2. **Multi-File Support**: Allow multiple file uploads for complex analyses
3. **Trace Visualization**: Add graphical trace flow diagram
4. **SQL Query Builder**: UI component for constructing queries
5. **Export Functionality**: Download trace data and analysis results
6. **Session Persistence**: Save and restore agent sessions
7. **Cost Tracking**: Real-time cost display for demo usage
