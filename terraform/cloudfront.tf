# ── S3 Frontend Bucket ────────────────────────────────────────────────────────
# Stores your React build output (index.html, JS, CSS, assets).
# NOT public — only CloudFront can read it via OAC.
resource "aws_s3_bucket" "frontend" {
  bucket = "${var.app_name}-frontend-${random_id.suffix.hex}"
  tags   = { Name = "${var.app_name}-frontend" }
}

resource "aws_s3_bucket_public_access_block" "frontend" {
  bucket                  = aws_s3_bucket.frontend.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# ── Origin Access Control ─────────────────────────────────────────────────────
# OAC lets CloudFront sign requests to S3 with SigV4.
# S3 bucket policy only accepts requests from this distribution.
resource "aws_cloudfront_origin_access_control" "frontend" {
  name                              = "${var.app_name}-oac"
  description                       = "OAC — CloudFront-only access to frontend S3 bucket"
  origin_access_control_origin_type = "s3"
  signing_behavior                  = "always"
  signing_protocol                  = "sigv4"
}

# ── S3 Bucket Policy ──────────────────────────────────────────────────────────
# Explicitly allows only this CloudFront distribution to read objects.
resource "aws_s3_bucket_policy" "frontend" {
  bucket = aws_s3_bucket.frontend.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Sid       = "AllowCloudFrontOAC"
      Effect    = "Allow"
      Principal = { Service = "cloudfront.amazonaws.com" }
      Action    = "s3:GetObject"
      Resource  = "${aws_s3_bucket.frontend.arn}/*"
      Condition = {
        StringEquals = {
          "AWS:SourceArn" = aws_cloudfront_distribution.main.arn
        }
      }
    }]
  })

  depends_on = [aws_cloudfront_distribution.main]
}

# ── CloudFront Distribution ───────────────────────────────────────────────────
# Two origins:
#   Origin 1 — S3 (serves index.html, JS, CSS)
#   Origin 2 — API Gateway (routes /auth/*, /biometric/*, /users/*, /health)
#
# This means your React app and API share one domain — no CORS issues in prod.
# WAF attaches here to protect both origins with one policy.
resource "aws_cloudfront_distribution" "main" {
  enabled             = true
  is_ipv6_enabled     = true
  default_root_object = "index.html"
  price_class         = "PriceClass_100"   # US + Europe edge locations (cheapest)
  web_acl_id          = aws_wafv2_web_acl.main.arn

  # ── Origin 1: S3 Frontend ─────────────────────────────────────────────────
  origin {
    origin_id                = "s3-frontend"
    domain_name              = aws_s3_bucket.frontend.bucket_regional_domain_name
    origin_access_control_id = aws_cloudfront_origin_access_control.frontend.id
  }

  # ── Origin 2: API Gateway ─────────────────────────────────────────────────
  origin {
    origin_id   = "api-gateway"
    domain_name = replace(aws_apigatewayv2_api.main.api_endpoint, "https://", "")

    custom_origin_config {
      http_port              = 80
      https_port             = 443
      origin_protocol_policy = "https-only"
      origin_ssl_protocols   = ["TLSv1.2"]
    }
  }

  # ── Default cache behaviour: S3 frontend ──────────────────────────────────
  # Vite builds assets with content hashes (main.abc123.js) so long TTLs are safe.
  default_cache_behavior {
    target_origin_id       = "s3-frontend"
    viewer_protocol_policy = "redirect-to-https"
    allowed_methods        = ["GET", "HEAD"]
    cached_methods         = ["GET", "HEAD"]
    compress               = true

    forwarded_values {
      query_string = false
      cookies { forward = "none" }
    }

    min_ttl     = 0
    default_ttl = 86400      # 1 day
    max_ttl     = 31536000   # 1 year for hashed assets
  }

  # ── /auth/* → API Gateway ─────────────────────────────────────────────────
  # Covers: /auth/signup, /auth/login, /auth/biometric/enroll, /auth/biometric/login
  ordered_cache_behavior {
    path_pattern           = "/auth/*"
    target_origin_id       = "api-gateway"
    viewer_protocol_policy = "https-only"
    allowed_methods        = ["DELETE", "GET", "HEAD", "OPTIONS", "PATCH", "POST", "PUT"]
    cached_methods         = ["GET", "HEAD"]
    compress               = true

    forwarded_values {
      query_string = true
      headers      = ["Authorization", "Content-Type", "Origin"]
      cookies { forward = "none" }
    }

    min_ttl     = 0
    default_ttl = 0   # never cache API responses
    max_ttl     = 0
  }

  # ── /biometric/* → API Gateway ────────────────────────────────────────────
  # Covers: /biometric/enrollments (list + delete)
  ordered_cache_behavior {
    path_pattern           = "/biometric/*"
    target_origin_id       = "api-gateway"
    viewer_protocol_policy = "https-only"
    allowed_methods        = ["DELETE", "GET", "HEAD", "OPTIONS", "PATCH", "POST", "PUT"]
    cached_methods         = ["GET", "HEAD"]
    compress               = true

    forwarded_values {
      query_string = true
      headers      = ["Authorization", "Content-Type", "Origin"]
      cookies { forward = "none" }
    }

    min_ttl     = 0
    default_ttl = 0
    max_ttl     = 0
  }

  # ── /users/* → API Gateway ────────────────────────────────────────────────
  # Covers: /users/profile (your profile endpoint)
  ordered_cache_behavior {
    path_pattern           = "/users/*"
    target_origin_id       = "api-gateway"
    viewer_protocol_policy = "https-only"
    allowed_methods        = ["DELETE", "GET", "HEAD", "OPTIONS", "PATCH", "POST", "PUT"]
    cached_methods         = ["GET", "HEAD"]
    compress               = true

    forwarded_values {
      query_string = true
      headers      = ["Authorization", "Content-Type", "Origin"]
      cookies { forward = "none" }
    }

    min_ttl     = 0
    default_ttl = 0
    max_ttl     = 0
  }

  # ── /health → API Gateway ─────────────────────────────────────────────────
  ordered_cache_behavior {
    path_pattern           = "/health"
    target_origin_id       = "api-gateway"
    viewer_protocol_policy = "https-only"
    allowed_methods        = ["GET", "HEAD"]
    cached_methods         = ["GET", "HEAD"]
    compress               = true

    forwarded_values {
      query_string = false
      cookies { forward = "none" }
    }

    min_ttl     = 0
    default_ttl = 0
    max_ttl     = 0
  }

  # SPA fallback — React Router: unknown paths serve index.html, not a 403
  custom_error_response {
    error_code         = 403
    response_code      = 200
    response_page_path = "/index.html"
  }

  custom_error_response {
    error_code         = 404
    response_code      = 200
    response_page_path = "/index.html"
  }

  restrictions {
    geo_restriction { restriction_type = "none" }
  }

  viewer_certificate {
    cloudfront_default_certificate = true   # free *.cloudfront.net cert
    # Replace with ACM cert if you add a custom domain later
  }

  tags = { Name = "${var.app_name}-cloudfront" }
}
