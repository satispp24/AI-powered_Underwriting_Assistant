import json
import boto3
import urllib3
import logging
import zipfile
import io
from botocore.exceptions import ClientError

logger = logging.getLogger()
logger.setLevel(logging.INFO)

s3_client = boto3.client('s3')
http = urllib3.PoolManager()

def send_response(event, context, response_status, response_data={}, reason=None):
    """Send response to CloudFormation"""
    response_url = event['ResponseURL']
    response_body = {
        'Status': response_status,
        'Reason': reason or f"See CloudWatch Log Stream: {context.log_stream_name}",
        'PhysicalResourceId': event.get('PhysicalResourceId', context.log_stream_name),
        'StackId': event['StackId'],
        'RequestId': event['RequestId'],
        'LogicalResourceId': event['LogicalResourceId'],
        'Data': response_data
    }
    
    json_response_body = json.dumps(response_body)
    headers = {
        'content-type': '',
        'content-length': str(len(json_response_body))
    }
    
    try:
        response = http.request('PUT', response_url, body=json_response_body, headers=headers)
        logger.info(f"Status code: {response.status}")
    except Exception as e:
        logger.error(f"send_response failed: {e}")

def get_content_type(filename):
    """Determine content type based on file extension"""
    if filename.endswith('.html'):
        return 'text/html'
    elif filename.endswith('.js'):
        return 'application/javascript'
    elif filename.endswith('.css'):
        return 'text/css'
    elif filename.endswith('.json'):
        return 'application/json'
    elif filename.endswith('.png'):
        return 'image/png'
    elif filename.endswith('.jpg') or filename.endswith('.jpeg'):
        return 'image/jpeg'
    elif filename.endswith('.svg'):
        return 'image/svg+xml'
    elif filename.endswith('.ico'):
        return 'image/x-icon'
    else:
        return 'application/octet-stream'

def deploy_frontend_from_layer(dest_bucket):
    """Deploy frontend files from Lambda layer to S3 bucket"""
    try:
        layer_path = '/opt'
        logger.info(f"Deploying frontend files from layer at {layer_path}")
        
        deployed_count = 0
        
        # Walk through all files in the layer directory
        import os
        for root, dirs, files in os.walk(layer_path):
            for file in files:
                full_path = os.path.join(root, file)
                # Get relative path from layer root
                relative_path = os.path.relpath(full_path, layer_path)
                
                # Skip if it's a directory or hidden file
                if file.startswith('.') or os.path.isdir(full_path):
                    continue
                
                try:
                    # Read file content
                    with open(full_path, 'rb') as f:
                        file_content = f.read()
                    
                    # Use relative path as S3 key
                    s3_key = relative_path
                    content_type = get_content_type(s3_key)
                    
                    # Upload to frontend bucket
                    s3_client.put_object(
                        Bucket=dest_bucket,
                        Key=s3_key,
                        Body=file_content,
                        ContentType=content_type
                    )
                    
                    deployed_count += 1
                    logger.info(f"Deployed {s3_key} ({content_type})")
                    
                except Exception as e:
                    logger.warning(f"Failed to deploy {relative_path}: {e}")
                    continue
        
        logger.info(f"Successfully deployed {deployed_count} frontend files")
        return deployed_count
        
    except Exception as e:
        logger.error(f"Error deploying frontend from layer: {e}")
        raise

def delete_s3_objects(bucket, prefix=""):
    """Delete all objects in bucket with given prefix"""
    try:
        paginator = s3_client.get_paginator('list_objects_v2')
        pages = paginator.paginate(Bucket=bucket, Prefix=prefix)
        
        deleted_count = 0
        for page in pages:
            if 'Contents' in page:
                objects_to_delete = [{'Key': obj['Key']} for obj in page['Contents']]
                if objects_to_delete:
                    s3_client.delete_objects(
                        Bucket=bucket,
                        Delete={'Objects': objects_to_delete}
                    )
                    deleted_count += len(objects_to_delete)
        
        logger.info(f"Deleted {deleted_count} objects from {bucket}")
        return deleted_count
        
    except Exception as e:
        logger.error(f"Error deleting objects: {e}")
        raise

def lambda_handler(event, context):
    logger.info(f"Received event: {json.dumps(event)}")
    
    try:
        request_type = event['RequestType']
        properties = event['ResourceProperties']
        
        dest_bucket = properties['DestBucket']
        
        if request_type in ['Create', 'Update']:
            logger.info(f"Deploying frontend from layer to s3://{dest_bucket}")
            deployed_count = deploy_frontend_from_layer(dest_bucket)
            send_response(event, context, 'SUCCESS', {'DeployedFiles': deployed_count})
            
        elif request_type == 'Delete':
            logger.info(f"Cleaning up frontend files in s3://{dest_bucket}")
            deleted_count = delete_s3_objects(dest_bucket)
            send_response(event, context, 'SUCCESS', {'DeletedFiles': deleted_count})
            
    except Exception as e:
        logger.error(f"Error in frontend deployment: {e}")
        send_response(event, context, 'FAILED', {}, str(e))