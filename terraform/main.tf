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

  backend "s3" {
    bucket       = "biometric-auth-tfstate-allen"
    key          = "biometric-auth/terraform.tfstate"
    region       = "us-east-1"
    use_lockfile = true    
    encrypt      = true
  }
}

provider "aws" {
  region = var.aws_region
}

# WAF must be in us-east-1 when attached to CloudFront
provider "aws" {
  alias  = "us_east_1"
  region = "us-east-1"
}

resource "random_id" "suffix" {
  byte_length = 4
}

# Rekognition face collection — stores face vectors for all enrolled users
resource "aws_rekognition_collection" "faces" {
  collection_id = var.rekognition_collection_id
  tags          = { Name = "${var.app_name}-face-collection" }
}

# CloudWatch log groups — created before Lambda so retention is set from the start
resource "aws_cloudwatch_log_group" "lambda" {
  name              = "/aws/lambda/${var.app_name}"
  retention_in_days = 30
  tags              = { Name = "${var.app_name}-lambda-logs" }
}

resource "aws_cloudwatch_log_group" "api_gateway" {
  name              = "/aws/apigateway/${var.app_name}"
  retention_in_days = 30
  tags              = { Name = "${var.app_name}-apigw-logs" }
}