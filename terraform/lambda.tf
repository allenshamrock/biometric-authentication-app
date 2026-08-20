# ── S3 Deployment Bucket ──────────────────────────────────────────────────────
# Stores Lambda zip files. GitHub Actions uploads here on every deploy.
resource "aws_s3_bucket" "deploy" {
  bucket = "${var.app_name}-deploy-${random_id.suffix.hex}"
  tags   = { Name = "${var.app_name}-deploy-bucket" }
}

resource "aws_s3_bucket_versioning" "deploy" {
  bucket = aws_s3_bucket.deploy.id
  versioning_configuration { status = "Enabled" }
}

resource "aws_s3_bucket_public_access_block" "deploy" {
  bucket                  = aws_s3_bucket.deploy.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# ── Placeholder zip ───────────────────────────────────────────────────────────
# Terraform needs something to create the Lambda with.
# GitHub Actions replaces this with real code on the first deploy.
data "archive_file" "placeholder" {
  type        = "zip"
  output_path = "${path.module}/placeholder.zip"
  source {
    content  = "def handler(event, context): return {'statusCode': 200, 'body': 'placeholder'}"
    filename = "handler.py"
  }
}

resource "aws_s3_object" "placeholder" {
  bucket = aws_s3_bucket.deploy.id
  key    = "placeholder.zip"
  source = data.archive_file.placeholder.output_path
  etag   = data.archive_file.placeholder.output_md5

  lifecycle {
    ignore_changes = [etag, source]   # GitHub Actions owns this after first deploy
  }
}

# ── Lambda Function ────────────────────────────────────────────────────────────
resource "aws_lambda_function" "api" {
  function_name = var.app_name
  role          = aws_iam_role.lambda.arn

  # Code location in S3 — GitHub Actions updates this on deploy
  s3_bucket = aws_s3_bucket.deploy.id
  s3_key    = aws_s3_object.placeholder.key

  # Runtime matches your local venv (python3.10 locally, 3.11 on Lambda is fine)
  # Python 3.11 is the recommended Lambda runtime — it's backward compatible
  runtime = "python3.11"

  # Mangum wraps your FastAPI app — this matches your main.py:
  # handler = Mangum(app, lifespan="off")
  # lambda_handler calls handler(event, context)
  handler = "app.main.lambda_handler"

  # 1024 MB gives proportionally more CPU — faster bcrypt hashing + Rekognition calls
  memory_size = 1024
  timeout     = 30

  # Lambda runs in private subnets — reaches RDS and VPC Endpoints from here
  vpc_config {
    subnet_ids         = [aws_subnet.private_a.id, aws_subnet.private_b.id]
    security_group_ids = [aws_security_group.lambda.id]
  }

  # Only non-sensitive config here — secrets come from Secrets Manager at runtime
  # Your config.py checks AWS_EXECUTION_ENV to decide whether to call Secrets Manager
  environment {
    variables = {
      AWS_EXECUTION_ENV = "AWS_Lambda_python3.11"   # triggers Secrets Manager path in config.py
      CORS_ORIGINS      = var.cors_origins           # overridden by Secrets Manager value at runtime
    }
  }

  depends_on = [
    aws_iam_role_policy_attachment.lambda_vpc,
    aws_cloudwatch_log_group.lambda,
    aws_s3_object.placeholder,
  ]

  # Terraform ignores code changes — GitHub Actions owns deployments
  lifecycle {
    ignore_changes = [s3_key, s3_object_version]
  }

  tags = { Name = "${var.app_name}-function" }
}
