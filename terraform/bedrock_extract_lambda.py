import json
import boto3
import os
import base64
import io
import urllib.parse
from pdf2image import convert_from_path
from datetime import datetime, timezone
import re

# Initialize AWS clients
s3 = boto3.client('s3')
bedrock_runtime = boto3.client(service_name='bedrock-runtime')
dynamodb_client = boto3.client('dynamodb')
jobs_table_name = os.environ.get('JOBS_TABLE_NAME')

# Document schemas
DOCUMENT_SCHEMAS = {
    "COMMERCIAL_PROPERTY_APPLICATION": {
        "agency_information": {
            "agency_name": "string",
            "agent_name": "string",
            "agent_phone": "string",
            "agent_email": "string"
        },
        "applicant_information": {
            "applicant_name": "string",
            "applicant_street": "string",
            "applicant_city": "string",
            "applicant_state": "string",
            "applicant_zip_code": "string",
            "business_type": "string"
        },
        "locations": [{
            "location_address": {
                "street": "string",
                "city": "string",
                "state": "string",
                "zip_code": "string"
            },
            "building_coverage_amount": "string",
            "construction_type": "string",
            "year_built": "string"
        }]
    },
    "FINANCIAL_STATEMENT": {
        "document_information": {
            "company_name": "string",
            "statement_date": "string"
        },
        "balance_sheet": {
            "total_assets": "number",
            "total_liabilities": "number",
            "total_equity": "number"
        },
        "income_statement": {
            "revenue": "number",
            "net_income": "number"
        }
    },
    "MEDICAL_REPORT": {
        "patient_information": {
            "patient_name": "string",
            "date_of_birth": "string",
            "patient_id": "string"
        },
        "diagnosis": {
            "primary_diagnosis": "string"
        },
        "treatment_plan": {
            "recommendations": "string"
        }
    }
}

def lambda_handler(event, context):
    print("Received event:", json.dumps(event))
    
    bucket = None
    key = None
    download_path = None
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
        
        safe_filename = os.path.basename(key)
        download_path = f'/tmp/{safe_filename}'
        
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
                        ':status_val': {'S': 'EXTRACTING'},
                        ':extractStartTsVal': {'S': timestamp_now}
                    }
                )
                print(f"Updated job {job_id} status to EXTRACTING")
            except Exception as ddb_e:
                print(f"Error updating DynamoDB: {str(ddb_e)}")
        
        # Download PDF from S3
        try:
            s3.download_file(bucket, key, download_path)
            print(f"Successfully downloaded to {download_path}")
        except Exception as e:
            print(f"Error downloading from S3: {e}")
            extraction_result["message"] = f"Error downloading from S3: {str(e)}"
            return extraction_result
        
        # Convert PDF to images
        try:
            max_pages = int(os.environ.get('MAX_PAGES_FOR_EXTRACTION', '10'))
            images = convert_from_path(download_path, dpi=200, fmt='JPEG', first_page=1, last_page=max_pages)
            print(f"Successfully converted {len(images)} pages to images")
            
            if not images:
                raise ValueError("No images extracted from PDF")
        except Exception as e:
            print(f"Error converting PDF to images: {e}")
            extraction_result["message"] = f"Error converting PDF: {str(e)}"
            return extraction_result
        
        # Get schema
        if document_type in DOCUMENT_SCHEMAS:
            schema = DOCUMENT_SCHEMAS[document_type]
        else:
            extraction_result["message"] = f"Unsupported document type: {document_type}"
            return extraction_result
        
        schema_json = json.dumps(schema, indent=2)
        
        # Prepare images for Bedrock
        image_byte_list = []
        for i, img in enumerate(images):
            buffer = io.BytesIO()
            img.save(buffer, format="JPEG")
            raw_bytes = buffer.getvalue()
            image_byte_list.append(raw_bytes)
        
        # Create prompt and call Bedrock
        prompt_text = f"""Extract information from this {document_type} document according to this schema:

{schema_json}

Guidelines:
1. Extract ONLY visible information
2. Use "N/A" for missing fields
3. Return valid JSON matching the schema
4. No explanations outside JSON

Return ONLY the JSON object."""
        
        converse_user_message_content = [{"text": prompt_text}]
        
        for i, raw_image_data in enumerate(image_byte_list):
            converse_user_message_content.append({"text": f"Page {i+1}:"})
            converse_user_message_content.append({
                "image": {
                    "format": "jpeg",
                    "source": {"bytes": raw_image_data}
                }
            })
        
        # Call Bedrock
        try:
            model_id = os.environ.get('BEDROCK_MODEL_ID', 'us.anthropic.claude-3-5-sonnet-20241022-v2:0')
            
            response = bedrock_runtime.converse(
                modelId=model_id,
                messages=[{"role": "user", "content": converse_user_message_content}],
                inferenceConfig={"maxTokens": 4096, "temperature": 0.0}
            )
        except Exception as e:
            print(f"Error calling Bedrock: {e}")
            extraction_result["message"] = f"Error calling Bedrock: {str(e)}"
            return extraction_result
        
        # Parse response
        output_message = response.get('output', {}).get('message', {})
        if not output_message:
            raise ValueError("Invalid Bedrock response format")
        
        assistant_response_content_list = output_message.get('content', [])
        if not assistant_response_content_list or 'text' not in assistant_response_content_list[0]:
            raise ValueError("Could not extract text from Bedrock response")
        
        assistant_response = assistant_response_content_list[0]['text']
        
        # Extract JSON from response
        try:
            extracted_data = json.loads(assistant_response)
            
            if not isinstance(extracted_data, dict):
                json_match = re.search(r'```json\s*([\s\S]*?)\s*```', assistant_response)
                if json_match:
                    extracted_data = json.loads(json_match.group(1))
                else:
                    json_match = re.search(r'(\{[\s\S]*\})', assistant_response)
                    if json_match:
                        extracted_data = json.loads(json_match.group(1))
                    else:
                        raise ValueError("Could not find valid JSON")
            
            # Update DynamoDB with results
            if job_id and jobs_table_name and extracted_data:
                try:
                    timestamp_now = datetime.now(timezone.utc).isoformat()
                    
                    inferred_insurance_type = None
                    if document_type in ["COMMERCIAL_PROPERTY_APPLICATION", "FINANCIAL_STATEMENT"]:
                        inferred_insurance_type = "property_casualty"
                    elif document_type in ["MEDICAL_REPORT"]:
                        inferred_insurance_type = "life"
                    
                    update_expression_parts = [
                        "SET #docType = :docType",
                        "#extDataJsonStr = :extDataJsonStrVal",
                        "#extTimestamp = :extTimestampVal"
                    ]
                    expression_attribute_names = {
                        '#docType': 'documentType',
                        '#extDataJsonStr': 'extractedDataJsonStr',
                        '#extTimestamp': 'extractionTimestamp'
                    }
                    expression_attribute_values = {
                        ':docType': {'S': document_type},
                        ':extDataJsonStrVal': {'S': json.dumps(extracted_data)},
                        ':extTimestampVal': {'S': timestamp_now}
                    }
                    
                    if inferred_insurance_type:
                        update_expression_parts.append("#insType = :insTypeVal")
                        expression_attribute_names['#insType'] = 'insuranceType'
                        expression_attribute_values[':insTypeVal'] = {'S': inferred_insurance_type}
                    
                    dynamodb_client.update_item(
                        TableName=jobs_table_name,
                        Key={'jobId': {'S': job_id}},
                        UpdateExpression=', '.join(update_expression_parts),
                        ExpressionAttributeNames=expression_attribute_names,
                        ExpressionAttributeValues=expression_attribute_values
                    )
                    print(f"Updated job {job_id} with extraction results")
                except Exception as ddb_e:
                    print(f"Error updating DynamoDB: {str(ddb_e)}")
            
            extraction_result = {
                "status": "SUCCESS",
                "message": f"Successfully extracted data from {document_type}",
                "document_type": document_type,
                "data": extracted_data
            }
            
        except Exception as e:
            print(f"Error parsing JSON: {e}")
            extraction_result["message"] = f"Error parsing extraction results: {str(e)}"
            return extraction_result
    
    except Exception as e:
        print(f"Unhandled exception: {e}")
        extraction_result["message"] = f"Unhandled error: {str(e)}"
    
    finally:
        if download_path and os.path.exists(download_path):
            try:
                os.remove(download_path)
                print(f"Cleaned up temporary file: {download_path}")
            except Exception as e:
                print(f"Error during cleanup: {e}")
    
    print(f"Final extraction result: {json.dumps(extraction_result)}")
    return extraction_result