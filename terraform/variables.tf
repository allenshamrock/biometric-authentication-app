variable "aws_region" {
  description = "AWS region for all resources"
  type        = string
  default     = "us-east-1"
}

variable "app_name" {
  description = "Application name — used as prefix for all resource names"
  type        = string
  default     = "biometric-auth"
}

variable "db_username" {
  description = "RDS master username"
  type        = string
  default     = "biometric_user"
}

variable "db_password" {
  description = "RDS master password — set in terraform.tfvars (gitignored)"
  type        = string
  sensitive   = true
}

variable "secret_key" {
  description = "JWT secret key — stored in Secrets Manager, never in code"
  type        = string
  sensitive   = true
}

variable "cors_origins" {
  description = "Comma-separated allowed CORS origins"
  type        = string
  default     = "http://localhost:5173"
}

variable "rekognition_collection_id" {
  description = "Rekognition face collection ID — must match app/config.py"
  type        = string
  default     = "biometric_auth_faces"   # matches your config.py default
}
