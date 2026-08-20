terraform {
  required_version = ">= 1.6"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.0"
    }
    archive = {
      source  = "hashicorp/archive"
      version = "~> 2.0"
    }
  }

  # Remote state — create S3 bucket + DynamoDB table manually first (see README)
  backend "s3" {
    bucket         = "biometric-auth-tfstate"
    key            = "biometric-auth/terraform.tfstate"
    region         = "us-east-1"
    dynamodb_table = "biometric-auth-tflock"
    encrypt        = true
  }
}

# Default provider — all resources except WAF use this
provider "aws" {
  region = var.aws_region
}

# WAF must be in us-east-1 when attached to CloudFront (global scope requirement)
provider "aws" {
  alias  = "us_east_1"
  region = "us-east-1"
}

# Random suffix keeps S3 bucket names globally unique
resource "random_id" "suffix" {
  byte_length = 4
}

# ── Rekognition Face Collection ────────────────────────────────────────────────
# Created once. Stores face vectors for all enrolled users.
# collection_id MUST match rekognition_collection_id in your app/config.py
resource "aws_rekognition_collection" "faces" {
  collection_id = var.rekognition_collection_id
  tags          = { Name = "${var.app_name}-face-collection" }
}

# ── CloudWatch Log Group for Lambda ───────────────────────────────────────────
# Created before Lambda so retention_in_days is applied from the start
resource "aws_cloudwatch_log_group" "lambda" {
  name              = "/aws/lambda/${var.app_name}"
  retention_in_days = 30
  tags              = { Name = "${var.app_name}-lambda-logs" }
}

# ── CloudWatch Log Group for API Gateway ──────────────────────────────────────
resource "aws_cloudwatch_log_group" "api_gateway" {
  name              = "/aws/apigateway/${var.app_name}"
  retention_in_days = 30
  tags              = { Name = "${var.app_name}-apigw-logs" }
}
