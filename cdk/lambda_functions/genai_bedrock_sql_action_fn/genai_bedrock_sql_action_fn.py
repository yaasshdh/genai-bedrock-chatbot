import json
import sqlite3
import logging
from typing import Dict, Any, List, Optional

# Configure logging
logger = logging.getLogger()
logger.setLevel(logging.INFO)

def get_demo_database() -> sqlite3.Connection:
    """
    Creates and returns demo database with sample sales data.
    
    Returns:
        sqlite3.Connection: In-memory SQLite database connection with sample data
    """
    conn = sqlite3.connect(':memory:')
    cursor = conn.cursor()
    
    # Create sample sales table
    cursor.execute('''
        CREATE TABLE sales (
            id INTEGER PRIMARY KEY,
            product TEXT NOT NULL,
            amount DECIMAL(10,2) NOT NULL,
            date TEXT NOT NULL,
            region TEXT,
            category TEXT
        )
    ''')
    
    # Insert sample data for demo
    sample_data = [
        (1, 'Widget A', 1500.00, '2024-01-15', 'North', 'Electronics'),
        (2, 'Widget B', 2300.00, '2024-01-16', 'South', 'Electronics'),
        (3, 'Widget A', 1800.00, '2024-01-17', 'East', 'Electronics'),
        (4, 'Widget C', 1200.00, '2024-01-18', 'West', 'Home'),
        (5, 'Widget B', 2500.00, '2024-01-19', 'North', 'Electronics'),
        (6, 'Widget D', 800.00, '2024-01-20', 'South', 'Home'),
        (7, 'Widget A', 1600.00, '2024-01-21', 'East', 'Electronics'),
        (8, 'Widget C', 1400.00, '2024-01-22', 'West', 'Home'),
        (9, 'Widget B', 2700.00, '2024-01-23', 'North', 'Electronics'),
        (10, 'Widget D', 900.00, '2024-01-24', 'South', 'Home')
    ]
    
    cursor.executemany(
        'INSERT INTO sales (id, product, amount, date, region, category) VALUES (?,?,?,?,?,?)', 
        sample_data
    )
    conn.commit()
    
    logger.info(f"Demo database created with {len(sample_data)} sample records")
    return conn

def extract_query_parameter(parameters: List[Dict[str, str]]) -> Optional[str]:
    """
    Extracts the SQL query parameter from Bedrock Agent event parameters.
    
    Args:
        parameters: List of parameter dictionaries from Bedrock Agent
        
    Returns:
        str: SQL query string or None if not found
    """
    for param in parameters:
        if param.get('name') == 'query':
            return param.get('value')
    return None

def validate_sql_query(query: str) -> bool:
    """
    Basic validation to ensure query is a SELECT statement.
    
    Args:
        query: SQL query string
        
    Returns:
        bool: True if query appears to be a safe SELECT statement
    """
    if not query:
        return False
    
    # Convert to lowercase and strip whitespace
    query_lower = query.strip().lower()
    
    # Only allow SELECT statements for demo safety
    if not query_lower.startswith('select'):
        return False
    
    # Block potentially dangerous keywords
    dangerous_keywords = ['drop', 'delete', 'insert', 'update', 'alter', 'create', 'truncate']
    for keyword in dangerous_keywords:
        if keyword in query_lower:
            return False
    
    return True

def execute_sql_query(query: str) -> Dict[str, Any]:
    """
    Executes SQL query against demo database and returns results.
    
    Args:
        query: SQL query string
        
    Returns:
        dict: Query results with 'results' array and 'row_count'
        
    Raises:
        Exception: If query execution fails
    """
    conn = get_demo_database()
    
    try:
        cursor = conn.cursor()
        cursor.execute(query)
        
        # Get column names
        columns = [description[0] for description in cursor.description] if cursor.description else []
        
        # Fetch all results
        rows = cursor.fetchall()
        
        # Convert rows to list of dictionaries
        results = []
        for row in rows:
            row_dict = dict(zip(columns, row))
            results.append(row_dict)
        
        logger.info(f"Query executed successfully, returned {len(results)} rows")
        
        return {
            "results": results,
            "row_count": len(results)
        }
        
    finally:
        conn.close()

def format_bedrock_response(
    action_group: str,
    api_path: str,
    http_method: str,
    status_code: int,
    response_body: Dict[str, Any]
) -> Dict[str, Any]:
    """
    Formats response in Bedrock Agent action group response structure.
    
    Args:
        action_group: Action group name
        api_path: API path
        http_method: HTTP method
        status_code: HTTP status code
        response_body: Response body data
        
    Returns:
        dict: Formatted Bedrock Agent response
    """
    return {
        "messageVersion": "1.0",
        "response": {
            "actionGroup": action_group,
            "apiPath": api_path,
            "httpMethod": http_method,
            "httpStatusCode": status_code,
            "responseBody": {
                "application/json": {
                    "body": json.dumps(response_body)
                }
            }
        }
    }

def lambda_handler(event: Dict[str, Any], context: Any) -> Dict[str, Any]:
    """
    AWS Lambda handler for SQL action group.
    
    Handles SQL query execution requests from Bedrock Agent.
    
    Expected event structure:
    {
        "actionGroup": "sql-action-group",
        "apiPath": "/execute-query",
        "httpMethod": "POST",
        "parameters": [
            {"name": "query", "value": "SELECT * FROM sales"}
        ]
    }
    
    Args:
        event: Lambda event from Bedrock Agent
        context: Lambda context
        
    Returns:
        dict: Bedrock Agent action group response
    """
    logger.info("SQL Action Lambda invoked", extra={"event": event})
    
    try:
        # Extract required fields from event
        action_group = event.get('actionGroup', 'sql-action-group')
        api_path = event.get('apiPath', '/execute-query')
        http_method = event.get('httpMethod', 'POST')
        parameters = event.get('parameters', [])
        
        # Extract SQL query from parameters
        query = extract_query_parameter(parameters)
        
        if not query:
            logger.warning("No query parameter provided in request")
            return format_bedrock_response(
                action_group, api_path, http_method, 400,
                {"error": "Missing required parameter 'query'"}
            )
        
        # Validate query for safety
        if not validate_sql_query(query):
            logger.warning(f"Invalid or unsafe query: {query}")
            return format_bedrock_response(
                action_group, api_path, http_method, 400,
                {"error": "Invalid query. Only SELECT statements are allowed."}
            )
        
        # Execute query
        logger.info(f"Executing SQL query: {query}")
        results = execute_sql_query(query)
        
        # Return successful response
        return format_bedrock_response(
            action_group, api_path, http_method, 200, results
        )
        
    except sqlite3.Error as e:
        logger.error(f"SQLite error: {str(e)}")
        return format_bedrock_response(
            action_group, api_path, http_method, 400,
            {"error": f"SQL execution error: {str(e)}"}
        )
        
    except Exception as e:
        logger.exception("Unexpected error in SQL Action Lambda")
        return format_bedrock_response(
            action_group, api_path, http_method, 500,
            {"error": f"Internal server error: {str(e)}"}
        )