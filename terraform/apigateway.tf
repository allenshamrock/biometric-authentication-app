# ── API Gateway HTTP API ───────────────────────────────────────────────────────
# HTTP API is ~70% cheaper than REST API ($1/million vs $3.50/million requests).
# WAF attaches to CloudFront (not here directly) — one policy covers everything.
resource "aws_apigatewayv2_api" "main" {
  name          = var.app_name
  protocol_type = "HTTP"

  # CORS handled here for direct API calls during local dev.
  # In production, requests go through CloudFront which handles CORS via headers.
  cors_configuration {
    allow_origins = split(",", var.cors_origins)
    allow_methods = ["GET", "POST", "PUT", "DELETE", "OPTIONS"]
    allow_headers = ["Content-Type", "Authorization"]
    max_age       = 300
  }

  tags = { Name = "${var.app_name}-http-api" }
}

# ── Lambda Integration ─────────────────────────────────────────────────────────
# AWS_PROXY passes the full request to Lambda and returns its response directly.
# payload_format_version 2.0 is required for Mangum (your Lambda adapter).
resource "aws_apigatewayv2_integration" "lambda" {
  api_id                 = aws_apigatewayv2_api.main.id
  integration_type       = "AWS_PROXY"
  integration_uri        = aws_lambda_function.api.invoke_arn
  payload_format_version = "2.0"
}

# ── Catch-all Route ────────────────────────────────────────────────────────────
# $default catches everything — FastAPI handles routing internally.
# No need for individual routes per endpoint (/auth/signup, /auth/login, etc.)
resource "aws_apigatewayv2_route" "default" {
  api_id    = aws_apigatewayv2_api.main.id
  route_key = "$default"
  target    = "integrations/${aws_apigatewayv2_integration.lambda.id}"
}

# ── Default Stage ──────────────────────────────────────────────────────────────
resource "aws_apigatewayv2_stage" "default" {
  api_id      = aws_apigatewayv2_api.main.id
  name        = "$default"
  auto_deploy = true

  # Throttling protects Lambda cold starts and RDS connection pool from spikes
  default_route_settings {
    throttling_burst_limit = 200   # short-term spike allowance
    throttling_rate_limit  = 100   # sustained requests/second
  }

  # Structured access logs — useful for debugging and CloudWatch Insights queries
  access_log_settings {
    destination_arn = aws_cloudwatch_log_group.api_gateway.arn
    format = jsonencode({
      requestId      = "$context.requestId"
      ip             = "$context.identity.sourceIp"
      requestTime    = "$context.requestTime"
      httpMethod     = "$context.httpMethod"
      routeKey       = "$context.routeKey"
      status         = "$context.status"
      responseLength = "$context.responseLength"
      errorMessage   = "$context.error.message"
    })
  }

  tags = { Name = "${var.app_name}-api-stage" }
}

# ── Lambda Permission ──────────────────────────────────────────────────────────
# Allows API Gateway to invoke the Lambda function
resource "aws_lambda_permission" "api_gateway" {
  statement_id  = "AllowAPIGatewayInvoke"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.api.function_name
  principal     = "apigateway.amazonaws.com"
  source_arn    = "${aws_apigatewayv2_api.main.execution_arn}/*/*"
}
