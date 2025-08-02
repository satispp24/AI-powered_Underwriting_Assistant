# CloudFront Origin Access Control
resource "aws_cloudfront_origin_access_control" "frontend" {
  name                              = "ai-underwriting-${local.account_id}-oac"
  origin_access_control_origin_type = "s3"
  signing_behavior                  = "always"
  signing_protocol                  = "sigv4"
}

# Custom Cache Policy to disable caching for API Gateway
resource "aws_cloudfront_cache_policy" "api_caching_disabled" {
  name    = "uw-workshop-api-disabledcache-${local.region}-${var.stack_name}"
  comment = "Disables caching for API calls. TTLs are 0."

  default_ttl = 0
  min_ttl     = 0
  max_ttl     = 0

  parameters_in_cache_key_and_forwarded_to_origin {
    enable_accept_encoding_gzip = false

    cookies_config {
      cookie_behavior = "none"
    }

    headers_config {
      header_behavior = "none"
    }

    query_strings_config {
      query_string_behavior = "none"
    }
  }
}

# CloudFront Distribution for Frontend
resource "aws_cloudfront_distribution" "frontend" {
  origin {
    domain_name              = aws_s3_bucket.frontend_bucket.bucket_regional_domain_name
    origin_id                = "S3Origin"
    origin_access_control_id = aws_cloudfront_origin_access_control.frontend.id
  }

  origin {
    domain_name = "${aws_api_gateway_rest_api.underwriting_api.id}.execute-api.${local.region}.amazonaws.com"
    origin_id   = "ApiGatewayOrigin"
    origin_path = "/prod"

    custom_origin_config {
      http_port              = 80
      https_port             = 443
      origin_protocol_policy = "https-only"
      origin_ssl_protocols   = ["TLSv1.2"]
    }
  }

  enabled             = true
  default_root_object = "index.html"
  price_class         = "PriceClass_100"

  default_cache_behavior {
    target_origin_id       = "S3Origin"
    viewer_protocol_policy = "redirect-to-https"
    cache_policy_id        = "658327ea-f89d-4fab-a63d-7e88639e58f6" # Managed-CachingOptimized
    allowed_methods        = ["DELETE", "GET", "HEAD", "OPTIONS", "PATCH", "POST", "PUT"]
    cached_methods         = ["GET", "HEAD"]
    compress               = true
  }

  ordered_cache_behavior {
    path_pattern           = "/api/documents/*"
    target_origin_id       = "ApiGatewayOrigin"
    viewer_protocol_policy = "redirect-to-https"
    allowed_methods        = ["DELETE", "GET", "HEAD", "OPTIONS", "PATCH", "POST", "PUT"]
    cached_methods         = ["GET", "HEAD"]
    cache_policy_id        = aws_cloudfront_cache_policy.api_caching_disabled.id
    origin_request_policy_id = "b689b0a8-53d0-40ab-baf2-68738e2966ac" # Managed-AllViewerExceptHostHeader
    compress               = true
  }

  ordered_cache_behavior {
    path_pattern           = "/api/jobs*"
    target_origin_id       = "ApiGatewayOrigin"
    viewer_protocol_policy = "redirect-to-https"
    allowed_methods        = ["GET", "HEAD", "OPTIONS"]
    cached_methods         = ["GET", "HEAD"]
    cache_policy_id        = aws_cloudfront_cache_policy.api_caching_disabled.id
    origin_request_policy_id = "b689b0a8-53d0-40ab-baf2-68738e2966ac"
    compress               = true
  }

  ordered_cache_behavior {
    path_pattern           = "/api/chat/*"
    target_origin_id       = "ApiGatewayOrigin"
    viewer_protocol_policy = "redirect-to-https"
    allowed_methods        = ["DELETE", "GET", "HEAD", "OPTIONS", "PATCH", "POST", "PUT"]
    cached_methods         = ["GET", "HEAD"]
    cache_policy_id        = aws_cloudfront_cache_policy.api_caching_disabled.id
    origin_request_policy_id = "b689b0a8-53d0-40ab-baf2-68738e2966ac"
    compress               = true
  }

  custom_error_response {
    error_code         = 400
    response_page_path = "/index.html"
    response_code      = 200
    error_caching_min_ttl = 10
  }

  custom_error_response {
    error_code         = 403
    response_page_path = "/index.html"
    response_code      = 200
    error_caching_min_ttl = 10
  }

  custom_error_response {
    error_code         = 404
    response_page_path = "/index.html"
    response_code      = 200
    error_caching_min_ttl = 10
  }

  custom_error_response {
    error_code         = 500
    response_page_path = "/index.html"
    response_code      = 200
    error_caching_min_ttl = 10
  }

  custom_error_response {
    error_code         = 502
    response_page_path = "/index.html"
    response_code      = 200
    error_caching_min_ttl = 10
  }

  custom_error_response {
    error_code         = 503
    response_page_path = "/index.html"
    response_code      = 200
    error_caching_min_ttl = 10
  }

  custom_error_response {
    error_code         = 504
    response_page_path = "/index.html"
    response_code      = 200
    error_caching_min_ttl = 10
  }

  restrictions {
    geo_restriction {
      restriction_type = "none"
    }
  }

  viewer_certificate {
    cloudfront_default_certificate = true
  }

  tags = local.common_tags
}