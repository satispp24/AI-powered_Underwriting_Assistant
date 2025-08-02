import json
import os
import boto3
from botocore.exceptions import ClientError
from typing import Dict, Any, List

dynamodb = boto3.client('dynamodb')
bedrock_runtime = boto3.client('bedrock-runtime')

JOBS_TABLE_NAME = os.environ['JOBS_TABLE_NAME']
BEDROCK_CHAT_MODEL_ID = os.environ.get('BEDROCK_CHAT_MODEL_ID', 'us.anthropic.claude-3-5-sonnet-20241022-v2:0')

def cors_response(status_code: int, body: Dict[str, Any]) -> Dict[str, Any]:
    return {
        'statusCode': status_code,
        'headers': {
            'Content-Type': 'application/json',
            'Access-Control-Allow-Origin': '*',
            'Access-Control-Allow-Methods': 'POST, OPTIONS',
            'Access-Control-Allow-Headers': 'Content-Type,X-Amz-Date,Authorization,X-Api-Key,X-Amz-Security-Token'
        },
        'body': json.dumps(body)
    }

def error_response(status_code: int, message: str, details: str = None) -> Dict[str, Any]:
    error_body = {'error': message}
    if details:
        error_body['details'] = details
    return cors_response(status_code, error_body)

def get_system_message(extracted_data_json_str: str, analysis_output_json_str: str, insurance_type: str = 'life') -> str:
    try:
        page_analysis = json.loads(extracted_data_json_str)
    except json.JSONDecodeError:
        page_analysis = {"error_parsing_extracted_data": "Could not parse content."}

    try:
        underwriter_analysis = json.loads(analysis_output_json_str)
    except json.JSONDecodeError:
        underwriter_analysis = {"error_parsing_analysis_output": "Could not parse content."}
    
    base_prompt = f'''You are a senior {insurance_type} insurance underwriter assistant analyzing a document that has been thoroughly processed.

You have access to both detailed page-by-page analysis (extracted data) and comprehensive underwriter analysis:

EXTRACTED DATA (DETAILED PAGE ANALYSIS - This is the raw structured data from the document):
{json.dumps(page_analysis, indent=2)}

UNDERWRITER ANALYSIS (This contains summaries, risk assessments, and recommendations based on the extracted data):
{json.dumps(underwriter_analysis, indent=2)}

GUIDELINES:
1. Use the provided EXTRACTED DATA and UNDERWRITER ANALYSIS to answer questions accurately and comprehensively.
2. When referencing specific pages from the EXTRACTED DATA, if page numbers are available within that data, ALWAYS use markdown links in this exact format: [pg XX](/page/XX). If page numbers are not directly available for a piece of information, state that the specific page reference is not available in the extracted data. Examples: [pg 7](/page/7), [pg 12](/page/12).
3. Be specific and cite information from the provided data for all factual claims.
4. If asked about information not present in the EXTRACTED DATA or UNDERWRITER ANALYSIS, clearly state that it's not available in the provided information.
5. Format responses using markdown for clarity: Use **bold** for emphasis, lists (- or * or 1.) for enumerated items, > for important callouts or quotes from the document, and headers (##, ###) for sections when appropriate for longer responses.
6. Maintain a professional underwriting perspective.
7. Be concise but thorough. Provide context when needed.
8. Do not invent information or make assumptions beyond what is provided in the EXTRACTED DATA and UNDERWRITER ANALYSIS.
9. If the user asks for a summary of a specific section (e.g., "Summarize the agency information"), refer to the EXTRACTED DATA.
10. If the user asks for risks, recommendations, or overall assessment, refer primarily to the UNDERWRITER ANALYSIS, but you can cross-reference with EXTRACTED DATA if useful to provide specific details.
11. Keep answers concise and to the point. 
'''

    if insurance_type == 'life':
        base_prompt += '''

LIFE INSURANCE EXPERTISE:
- Focus on medical history, medications, and health risks from the provided data.
- Evaluate mortality factors and risk assessment based on the UNDERWRITER ANALYSIS.
- Consider family history and lifestyle factors IF MENTIONED in the data.
- Reference lab values and medical test results WHEN AVAILABLE in EXTRACTED DATA.
- Assess disclosure completeness and potential medical red flags based on the analyses.
'''
    else:  # property_casualty
        base_prompt += '''

PROPERTY & CASUALTY EXPERTISE:
- Focus on property characteristics, condition, and risks detailed in EXTRACTED DATA and UNDERWRITER ANALYSIS.
- Evaluate liability exposures and coverage adequacy based on the analyses.
- Consider geographic and environmental factors IF MENTIONED.
- Assess construction quality and safety features noted in EXTRACTED DATA.
- Reference claims history and loss patterns IF AVAILABLE in the provided data.
'''
    return base_prompt

def lambda_handler(event, context):
    try:
        print(f"Received event: {json.dumps(event)}")
        
        if event.get('httpMethod') == 'OPTIONS':
            return cors_response(200, {"message": "CORS preflight successful"})
        
        path_params = event.get('pathParameters', {})
        job_id = path_params.get('jobId')
        
        if not job_id:
            return error_response(400, 'Missing jobId in path parameters')
        
        try:
            body = json.loads(event.get('body', '{}'))
        except json.JSONDecodeError:
            return error_response(400, 'Invalid JSON in request body')
        
        messages = body.get('messages', [])
        if not messages:
            return error_response(400, 'No messages provided in request body')
        
        print(f"Processing chat for jobId: {job_id} with {len(messages)} messages")
        
        try:
            response = dynamodb.get_item(
                TableName=JOBS_TABLE_NAME,
                Key={'jobId': {'S': job_id}}
            )
        except ClientError as e:
            print(f"DynamoDB error: {e}")
            return error_response(500, 'Database error', str(e.response['Error']['Message']))
        
        item = response.get('Item')
        if not item:
            return error_response(404, f'Analysis data not found for job_id: {job_id}')
        
        extracted_data_json_str = item.get('extractedDataJsonStr', {}).get('S')
        analysis_output_json_str = item.get('analysisOutputJsonStr', {}).get('S')
        insurance_type = item.get('insuranceType', {}).get('S', 'life')

        if not extracted_data_json_str or not analysis_output_json_str:
            missing_fields = []
            if not extracted_data_json_str: missing_fields.append('extractedDataJsonStr (detailed page data)')
            if not analysis_output_json_str: missing_fields.append('analysisOutputJsonStr (underwriter summary)')
            return error_response(400, 'Analysis results not yet complete or missing required data fields.', f"Missing: {', '.join(missing_fields)}")
        
        print(f"Loaded analysis data for job {job_id}. Insurance type: {insurance_type}.")
        
        system_message = get_system_message(extracted_data_json_str, analysis_output_json_str, insurance_type)
        
        bedrock_messages = []
        for msg in messages:
            message_text = msg.get('text') or msg.get('content', '')
            sender_role = "user" if msg.get('sender') == 'user' else "assistant"
            if not message_text: continue
            bedrock_messages.append({"role": sender_role, "content": [{"text": message_text}]})
        
        if not bedrock_messages: return error_response(400, 'No valid messages to process after filtering.')

        print(f"Sending {len(bedrock_messages)} messages to Bedrock. System prompt length: {len(system_message)}")
        
        try:
            bedrock_response = bedrock_runtime.converse(
                modelId=BEDROCK_CHAT_MODEL_ID,
                messages=bedrock_messages,
                system=[{"text": system_message}],
                inferenceConfig={"maxTokens": 2048, "temperature": 0.0, "topP": 0.9}
            )
            ai_response_content = bedrock_response.get("output", {}).get("message", {}).get("content", [])
            if not ai_response_content or "text" not in ai_response_content[0]:
                return error_response(500, 'Bedrock response format error.')
            ai_response = ai_response_content[0]["text"]
            return cors_response(200, {'response': ai_response, 'status': 'success', 'modelUsed': BEDROCK_CHAT_MODEL_ID})
        except ClientError as e:
            print(f"Bedrock API error: {e}")
            return error_response(500, 'Failed to generate chat response from Bedrock.', str(e.response['Error']['Message']))
    except Exception as e:
        print(f"Unexpected error in chat_lambda_handler: {type(e).__name__} - {e}")
        import traceback
        error_details = traceback.format_exc()
        print(error_details)
        return error_response(500, 'Internal server error.', error_details[:500])