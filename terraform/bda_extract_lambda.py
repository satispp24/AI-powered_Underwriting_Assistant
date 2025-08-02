import json
import boto3
import os
import time
import urllib.parse
from datetime import datetime, timezone

# Initialize AWS clients
s3 = boto3.client('s3')
bedrock_data_automation = boto3.client('bedrock-data-automation')
dynamodb_client = boto3.client('dynamodb')
jobs_table_name = os.environ.get('JOBS_TABLE_NAME')

def lambda_handler(event, context):
    print("Received event:", json.dumps(event))
    
    bucket = None
    key = None
    document_type = None
    extraction_result = {"status": "ERROR", "message": "Processing not completed", "data": {}}
    job_id = None
    
    try:
        # Extract input parameters
        bucket = event['detail']['bucket']['name']
        encoded_key = event['detail']['object']['key']
        key = urllib.parse.unquote_plus(encoded_key)
        
        classification_output = event.get('classification')
        if isinstance(classification_output, dict):
            document_type = classification_output.get('classification', 'OTHER')
            job_id = classification_output.get('jobId')
        elif isinstance(classification_output, str):
            document_type = classification_output
        else:
            document_type = 'OTHER'
        
        if not bucket or not key:
            raise ValueError("Missing S3 bucket or key")
        
        print(f"Processing s3://{bucket}/{key} with document type: {document_type}")
        
        # Update DynamoDB status
        if job_id and jobs_table_name:
            try:
                timestamp_now = datetime.now(timezone.utc).isoformat()
                dynamodb_client.update_item(
                    TableName=jobs_table_name,
                    Key={'jobId': {'S': job_id}},
                    UpdateExpression="SET #status_attr = :status_val, #extractStartTs = :extractStartTsVal",
                    ExpressionAttributeNames={
                        '#status_attr': 'status',
                        '#extractStartTs': 'extractionStartTimestamp'
                    },
                    ExpressionAttributeValues={
                        ':status_val': {'S': 'EXTRACTING_BDA'},
                        ':extractStartTsVal': {'S': timestamp_now}
                    }
                )
                print(f"Updated job {job_id} status to EXTRACTING_BDA")
            except Exception as ddb_e:
                print(f"Error updating DynamoDB: {str(ddb_e)}")
        
        # Get BDA project ARN
        bda_project_arn = os.environ.get('BDA_PROJECT_ARN')
        if not bda_project_arn or bda_project_arn == 'UPDATE_WITH_YOUR_BDA_PROJECT_ARN':
            extraction_result["message"] = "BDA_PROJECT_ARN not configured. Please update the environment variable."
            return extraction_result
        
        # Start BDA extraction job
        try:
            print(f"Starting BDA extraction job for s3://{bucket}/{key}")
            
            response = bedrock_data_automation.invoke_data_automation_async(
                projectArn=bda_project_arn,
                inputConfiguration={
                    's3InputConfiguration': {
                        's3Uri': f's3://{bucket}/{key}'
                    }
                },
                outputConfiguration={
                    's3OutputConfiguration': {
                        's3Uri': f's3://{os.environ["TARGET_BUCKET_NAME"]}/bda-output/'
                    }
                }
            )
            
            invocation_arn = response['invocationArn']
            print(f"BDA job started with invocation ARN: {invocation_arn}")
            
        except Exception as e:
            print(f"Error starting BDA job: {e}")
            extraction_result["message"] = f"Error starting BDA job: {str(e)}"
            return extraction_result
        
        # Poll for completion
        poll_interval = int(os.environ.get('POLL_INTERVAL_SECONDS', '15'))
        max_attempts = int(os.environ.get('MAX_POLL_ATTEMPTS', '40'))
        
        for attempt in range(max_attempts):
            try:
                print(f"Polling attempt {attempt + 1}/{max_attempts}")
                
                status_response = bedrock_data_automation.get_data_automation_status(
                    invocationArn=invocation_arn
                )
                
                status = status_response['status']
                print(f"BDA job status: {status}")
                
                if status == 'Completed':
                    # Get the results
                    try:
                        output_s3_uri = status_response.get('outputConfiguration', {}).get('s3OutputConfiguration', {}).get('s3Uri')
                        if output_s3_uri:
                            # Parse S3 URI to get bucket and key
                            output_bucket = output_s3_uri.replace('s3://', '').split('/')[0]
                            output_key_prefix = '/'.join(output_s3_uri.replace('s3://', '').split('/')[1:])
                            
                            # List objects to find the result file
                            list_response = s3.list_objects_v2(
                                Bucket=output_bucket,
                                Prefix=output_key_prefix
                            )
                            
                            if 'Contents' in list_response:
                                # Get the first result file (usually JSON)
                                result_key = list_response['Contents'][0]['Key']
                                
                                # Download and parse the result
                                result_obj = s3.get_object(Bucket=output_bucket, Key=result_key)
                                result_content = result_obj['Body'].read().decode('utf-8')
                                extracted_data = json.loads(result_content)
                                
                                print(f"Successfully extracted data using BDA")
                                
                                # Update DynamoDB with results
                                if job_id and jobs_table_name:
                                    try:
                                        timestamp_now = datetime.now(timezone.utc).isoformat()
                                        
                                        # Infer insurance type for BDA results
                                        inferred_insurance_type = "property_casualty"  # Crime reports are typically P&C
                                        
                                        dynamodb_client.update_item(
                                            TableName=jobs_table_name,
                                            Key={'jobId': {'S': job_id}},
                                            UpdateExpression="SET #docType = :docType, #extDataJsonStr = :extDataJsonStrVal, #extTimestamp = :extTimestampVal, #insType = :insTypeVal",
                                            ExpressionAttributeNames={
                                                '#docType': 'documentType',
                                                '#extDataJsonStr': 'extractedDataJsonStr',
                                                '#extTimestamp': 'extractionTimestamp',
                                                '#insType': 'insuranceType'
                                            },
                                            ExpressionAttributeValues={
                                                ':docType': {'S': document_type},
                                                ':extDataJsonStrVal': {'S': json.dumps(extracted_data)},
                                                ':extTimestampVal': {'S': timestamp_now},
                                                ':insTypeVal': {'S': inferred_insurance_type}
                                            }
                                        )
                                        print(f"Updated job {job_id} with BDA extraction results")
                                    except Exception as ddb_e:
                                        print(f"Error updating DynamoDB: {str(ddb_e)}")
                                
                                extraction_result = {
                                    "status": "SUCCESS",
                                    "message": f"Successfully extracted data from {document_type} using BDA",
                                    "document_type": document_type,
                                    "data": extracted_data,
                                    "extraction_method": "BDA"
                                }
                                break
                            else:
                                raise Exception("No result files found in BDA output")
                        else:
                            raise Exception("No output S3 URI in BDA response")
                    except Exception as e:
                        print(f"Error processing BDA results: {e}")
                        extraction_result["message"] = f"Error processing BDA results: {str(e)}"
                        break
                
                elif status == 'Failed':
                    error_message = status_response.get('failureReason', 'Unknown error')
                    print(f"BDA job failed: {error_message}")
                    extraction_result["message"] = f"BDA job failed: {error_message}"
                    break
                
                elif status in ['InProgress', 'Pending']:
                    print(f"BDA job still running, waiting {poll_interval} seconds...")
                    time.sleep(poll_interval)
                else:
                    print(f"Unknown BDA job status: {status}")
                    extraction_result["message"] = f"Unknown BDA job status: {status}"
                    break
                    
            except Exception as e:
                print(f"Error polling BDA job status: {e}")
                extraction_result["message"] = f"Error polling BDA job: {str(e)}"
                break
        else:
            # Max attempts reached
            print(f"BDA job did not complete within {max_attempts} attempts")
            extraction_result["message"] = f"BDA job timeout after {max_attempts} attempts"
    
    except Exception as e:
        print(f"Unhandled exception: {e}")
        extraction_result["message"] = f"Unhandled error: {str(e)}"
    
    print(f"Final BDA extraction result: {json.dumps(extraction_result)}")
    return extraction_result