output "cloudfront_domain" {
  description = "Your app's public URL — open this in the browser"
  value       = "https://${aws_cloudfront_distribution.main.domain_name}"
}

output "cloudfront_distribution_id" {
  description = "Used in GitHub Actions to invalidate the cache on deploy"
  value       = aws_cloudfront_distribution.main.id
}

output "api_url" {
  description = "Direct API Gateway URL — used during dev, not needed in prod (CloudFront proxies)"
  value       = aws_apigatewayv2_stage.default.invoke_url
}

output "deploy_bucket" {
  description = "S3 bucket where GitHub Actions uploads lambda.zip"
  value       = aws_s3_bucket.deploy.bucket
}

output "frontend_bucket" {
  description = "S3 bucket where GitHub Actions uploads the React build"
  value       = aws_s3_bucket.frontend.bucket
}

output "rds_endpoint" {
  description = "RDS host — used when building the database_url secret"
  value       = aws_db_instance.postgres.endpoint
  sensitive   = true
}

output "lambda_function_name" {
  description = "Lambda function name — used in GitHub Actions deploy commands"
  value       = aws_lambda_function.api.function_name
}

output "database_secret_arn" {
  description = "Secrets Manager ARN for the database secret"
  value       = aws_secretsmanager_secret.database.arn
}

output "app_secret_arn" {
  description = "Secrets Manager ARN for the app secret"
  value       = aws_secretsmanager_secret.app.arn
}
