# Bedrock Agent Configuration Guide

## Existing Agent: code-generation-poc (UBXCD130UB)

This guide documents the configuration requirements for the existing Bedrock Agent to support the 4-phase demo.

### Agent Details
- **Agent ID**: UBXCD130UB
- **Agent Name**: code-generation-poc
- **Knowledge Base**: code-generation-poc (UPMGEMLVYO)

### Required Configuration for Demo

#### Phase 3: SQL Action Group Configuration

The agent must be configured with a SQL Action Group to enable database query capabilities:

1. **Action Group Name**: `sql-action-group`
2. **Lambda Function**: Use the SQL Action Lambda deployed by CDK stack
3. **OpenAPI Schema**: Use `cdk/bedrock_agent_schemas/sql-action-schema.json`
4. **Description**: "Execute SQL queries against demo database"

**Manual Configuration Steps:**
1. Open AWS Bedrock Console
2. Navigate to Agents → code-generation-poc
3. Go to Action Groups section
4. Add new Action Group:
   - Name: `sql-action-group`
   - Description: "Execute SQL queries against demo database"
   - Lambda Function: Select the SQL Action Lambda from CDK outputs
   - OpenAPI Schema: Upload `sql-action-schema.json`
5. Save and create new agent version
6. Update agent alias to point to new version

#### Phase 4: Code Interpreter Configuration

The agent must have Code Interpreter enabled:

1. **Code Interpreter**: Enabled
2. **IAM Role**: Use the Bedrock Agent Role created by CDK stack
3. **S3 Access**: Role must have read access to attachment bucket

**Manual Configuration Steps:**
1. Open AWS Bedrock Console
2. Navigate to Agents → code-generation-poc
3. Go to Agent Configuration
4. Enable Code Interpreter
5. Set IAM Role to the BedrockAgentRole from CDK outputs
6. Save and create new agent version
7. Update agent alias to point to new version

### Agent Instructions

The agent should be configured with instructions that support both SQL queries and file analysis:

```
You are a helpful AI assistant that can help with data analysis tasks. You have access to:

1. A SQL database with sales and product information. Use the sql-action-group to execute queries when users ask about sales data, revenue, products, or database information.

2. Code Interpreter capabilities to analyze uploaded files. When users upload CSV files or other data files, use Python code to analyze the data and provide insights.

For SQL queries:
- Use the execute-query action to run SELECT statements
- Focus on sales analysis, product performance, and revenue insights
- Always explain your query logic

For file analysis:
- Use pandas, matplotlib, and other Python libraries as needed
- Create visualizations when appropriate
- Provide clear explanations of your analysis

Always be helpful and provide detailed explanations of your analysis process.
```

### Foundation Model Configuration

Recommended model: **Claude 3.5 Sonnet** for best reasoning capabilities

### Verification Checklist

After configuration, verify:

- [ ] Agent appears in chatbot frontend dropdown
- [ ] Agent alias is selectable
- [ ] SQL Action Group is configured and functional
- [ ] Code Interpreter is enabled
- [ ] IAM role has S3 read permissions
- [ ] Knowledge Base is accessible for RAG queries
- [ ] Agent instructions are updated

### Testing Commands

**Phase 3 (SQL) Test:**
```
"What are the total sales by product in our database?"
```

**Phase 4 (Code Interpreter) Test:**
```
Upload financial_data.csv and ask: "Analyze this financial data and create a summary with visualizations"
```

### Troubleshooting

**Common Issues:**

1. **Agent not appearing in frontend**: Check if agent is in PREPARED status and alias exists
2. **SQL queries failing**: Verify Action Group Lambda permissions and schema
3. **File analysis failing**: Check IAM role S3 permissions and Code Interpreter enablement
4. **Trace not showing**: Ensure enableTrace=True in Lambda function (already configured)

### Related Resources

- SQL Action Lambda: `cdk/lambda_functions/genai_bedrock_sql_action_fn/`
- OpenAPI Schema: `cdk/bedrock_agent_schemas/sql-action-schema.json`
- Agent IAM Role: Created by CDK stack, check CloudFormation outputs
- Knowledge Base: code-generation-poc (UPMGEMLVYO)