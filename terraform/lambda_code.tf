# Archive files for Lambda functions
data "archive_file" "api_handler" {
  type        = "zip"
  output_path = "api_handler.zip"
  source {
    content = <<EOF
import json
import boto3
import uuid
from datetime import datetime, timezone
import os

s3_client = boto3.client('s3')
dynamodb_client = boto3.client('dynamodb')
stepfunctions_client = boto3.client('stepfunctions')

def lambda_handler(event, context):
    print(f"Event: {json.dumps(event)}")
    print(f"HTTP Method: {event.get('httpMethod')}")
    print(f"Path: {event.get('path')}")
    print(f"Resource: {event.get('resource')}")
    print(f"Headers: {event.get('headers', {})}")
    
    try:
        http_method = event['httpMethod']
        path = event['path']
        resource = event.get('resource', '')
        
        if path == '/api/documents/upload' and http_method == 'POST':
            return handle_upload(event)
        elif path.startswith('/api/documents/status/') and http_method == 'GET':
            return handle_status(event)
        elif resource == '/api/jobs/{jobId}' and http_method == 'GET':
            return handle_get_job(event)
        else:
            print(f"No matching route found for path: {path}, method: {http_method}, resource: {resource}")
            return {
                'statusCode': 404,
                'headers': {
                    'Content-Type': 'application/json',
                    'Access-Control-Allow-Origin': '*'
                },
                'body': json.dumps({
                    'error': 'Not found',
                    'received_path': path,
                    'received_method': http_method,
                    'received_resource': resource
                })
            }
    except Exception as e:
        print(f"Error: {str(e)}")
        return {
            'statusCode': 500,
            'headers': {
                'Content-Type': 'application/json',
                'Access-Control-Allow-Origin': '*'
            },
            'body': json.dumps({'error': str(e)})
        }

def handle_upload(event):
    jobs_table_name = os.environ['JOBS_TABLE_NAME']
    document_bucket = os.environ['DOCUMENT_BUCKET']

    body = json.loads(event['body'])
    original_filename = body.get('filename', f'document_{uuid.uuid4()}.pdf')
    
    job_id = str(uuid.uuid4())
    s3_key = f"uploads/{job_id}/{original_filename}" 

    try:
        timestamp = datetime.now(timezone.utc).isoformat()
        dynamodb_client.put_item(
            TableName=jobs_table_name,
            Item={
                'jobId': {'S': job_id},
                'originalFilename': {'S': original_filename},
                's3Key': {'S': s3_key},
                'uploadTimestamp': {'S': timestamp},
                'status': {'S': 'UPLOAD_PENDING'}
            }
        )
        print(f"Successfully created job record for jobId: {job_id}")
    except Exception as e_dynamo:
        print(f"Error creating job record in DynamoDB for {job_id}: {str(e_dynamo)}")
        return {
            'statusCode': 500,
            'headers': {
                'Content-Type': 'application/json',
                'Access-Control-Allow-Origin': '*'
            },
            'body': json.dumps({'error': f'Failed to create job record: {str(e_dynamo)}'})
        }

    presigned_url = s3_client.generate_presigned_url(
        'put_object',
        Params={
            'Bucket': document_bucket,
            'Key': s3_key,
            'ContentType': body.get('contentType', 'application/pdf')
        },
        ExpiresIn=3600
    )
    
    return {
        'statusCode': 200,
        'headers': {
            'Content-Type': 'application/json',
            'Access-Control-Allow-Origin': '*'
        },
        'body': json.dumps({
            'uploadUrl': presigned_url,
            'jobId': job_id,
            's3Key': s3_key
        })
    }

def handle_get_job(event):
    jobs_table_name = os.environ['JOBS_TABLE_NAME']
    document_bucket = os.environ['DOCUMENT_BUCKET']

    try:
        path_parameters = event.get('pathParameters') or {}
        job_id = path_parameters.get('jobId')
        
        if not job_id:
            return {
                'statusCode': 400,
                'headers': {
                    'Content-Type': 'application/json',
                    'Access-Control-Allow-Origin': '*'
                },
                'body': json.dumps({'error': 'Missing jobId parameter'})
            }
        
        print(f"Fetching job details for jobId: {job_id}")
        
        response = dynamodb_client.get_item(
            TableName=jobs_table_name,
            Key={'jobId': {'S': job_id}}
        )
        
        if 'Item' not in response:
            return {
                'statusCode': 404,
                'headers': {
                    'Content-Type': 'application/json',
                    'Access-Control-Allow-Origin': '*'
                },
                'body': json.dumps({'error': f'Job {job_id} not found'})
            }
        
        job_item = deserialize_dynamodb_item(response['Item'])
        
        s3_key_from_item = job_item.get('s3Key')
        presigned_url_for_pdf = None
        if s3_key_from_item and document_bucket:
            try:
                presigned_url_for_pdf = s3_client.generate_presigned_url(
                    'get_object',
                    Params={
                        'Bucket': document_bucket,
                        'Key': s3_key_from_item
                    },
                    ExpiresIn=3600
                )
                job_item['s3_presigned_url'] = presigned_url_for_pdf
                print(f"Generated presigned URL for s3://{document_bucket}/{s3_key_from_item}")
            except Exception as e_s3_url:
                print(f"Error generating presigned URL for {s3_key_from_item}: {str(e_s3_url)}")
        
        return {
            'statusCode': 200,
            'headers': {
                'Content-Type': 'application/json',
                'Access-Control-Allow-Origin': '*'
            },
            'body': json.dumps(job_item)
        }
        
    except Exception as e:
        print(f"Error fetching job {job_id}: {str(e)}")
        return {
            'statusCode': 500,
            'headers': {
                'Content-Type': 'application/json',
                'Access-Control-Allow-Origin': '*'
            },
            'body': json.dumps({'error': f'Failed to fetch job: {str(e)}'})
        }

def deserialize_dynamodb_item(item):
    result = {}
    for key, value in item.items():
        if 'S' in value:
            result[key] = value['S']
        elif 'N' in value:
            result[key] = float(value['N']) if '.' in value['N'] else int(value['N'])
        elif 'BOOL' in value:
            result[key] = value['BOOL']
        elif 'M' in value:
            result[key] = deserialize_dynamodb_item(value['M'])
        elif 'L' in value:
            result[key] = [deserialize_dynamodb_item({'item': v})['item'] for v in value['L']]
        elif 'NULL' in value:
            result[key] = None
        else:
            result[key] = value
    return result

def handle_status(event):
    execution_arn = event['pathParameters']['executionArn']
    
    response = stepfunctions_client.describe_execution(
        executionArn=execution_arn
    )
    
    return {
        'statusCode': 200,
        'headers': {
            'Content-Type': 'application/json',
            'Access-Control-Allow-Origin': '*'
        },
        'body': json.dumps({
            'status': response['status'],
            'output': response.get('output'),
            'startDate': response['startDate'].isoformat(),
            'stopDate': response.get('stopDate', '').isoformat() if response.get('stopDate') else None
        })
    }
EOF
    filename = "index.py"
  }
}

data "archive_file" "classify" {
  type        = "zip"
  output_path = "classify.zip"
  source {
    content = <<EOF
import json

def lambda_handler(event, context):
    return {
        'statusCode': 200,
        'body': json.dumps('Hello from Lambda!')
    }
EOF
    filename = "index.py"
  }
}

data "archive_file" "bedrock_extract" {
  type        = "zip"
  output_path = "bedrock_extract.zip"
  source {
    content = file("${path.module}/bedrock_extract_lambda.py")
    filename = "index.py"
  }
}

data "archive_file" "bda_extract" {
  type        = "zip"
  output_path = "bda_extract.zip"
  source {
    content = <<EOF
import json

def lambda_handler(event, context):
    return {
        'statusCode': 200,
        'body': json.dumps('Hello from BDA Extract Lambda!')
    }
EOF
    filename = "index.py"
  }
}

data "archive_file" "analyze" {
  type        = "zip"
  output_path = "analyze.zip"
  source {
    content = file("${path.module}/analyze_lambda.py")
    filename = "index.py"
  }
}

data "archive_file" "act" {
  type        = "zip"
  output_path = "act.zip"
  source {
    content = <<EOF
import json

def lambda_handler(event, context):
    return {
        'statusCode': 200,
        'body': json.dumps('Hello from Lambda!')
    }
EOF
    filename = "index.py"
  }
}

data "archive_file" "chat" {
  type        = "zip"
  output_path = "chat.zip"
  source {
    content = file("${path.module}/chat_lambda.py")
    filename = "index.py"
  }
}

data "archive_file" "frontend_deployment" {
  type        = "zip"
  output_path = "frontend_deployment.zip"
  source {
    content = file("${path.module}/frontend_deployment_lambda.py")
    filename = "index.py"
  }
}