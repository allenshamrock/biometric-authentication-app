# ── Secrets Manager ───────────────────────────────────────────────────────────
# All sensitive config lives here — Lambda reads them at runtime via boto3.
# Your config.py calls get_secret_value() on these two secret IDs.
# Never stored in Lambda env vars, never in source code.

# Secret 1: Database connection string
# Secret ID: "biometric-auth/database"
# Your config.py reads: DATABASE_URL from this secret
resource "aws_secretsmanager_secret" "database" {
  name                    = "${var.app_name}/database"
  description             = "RDS PostgreSQL connection string"
  recovery_window_in_days = 7
  tags                    = { Name = "${var.app_name}-database-secret" }
}

resource "aws_secretsmanager_secret_version" "database" {
  secret_id = aws_secretsmanager_secret.database.id

  # Builds the full connection string from RDS outputs automatically.
  # sslmode=require — RDS rejects unencrypted connections.
  secret_string = jsonencode({
    database_url = "postgresql://${var.db_username}:${var.db_password}@${aws_db_instance.postgres.endpoint}/biometric_auth?sslmode=require"
  })

  depends_on = [aws_db_instance.postgres]
}

# Secret 2: App secrets (JWT key + Rekognition collection)
# Secret ID: "biometric-auth/app"
# Your config.py reads: secret_key, rekognition_collection_id from this secret
resource "aws_secretsmanager_secret" "app" {
  name                    = "${var.app_name}/app"
  description             = "JWT secret key and app configuration"
  recovery_window_in_days = 7
  tags                    = { Name = "${var.app_name}-app-secret" }
}

resource "aws_secretsmanager_secret_version" "app" {
  secret_id = aws_secretsmanager_secret.app.id

  secret_string = jsonencode({
    secret_key                = var.secret_key
    rekognition_collection_id = var.rekognition_collection_id
    cors_origins              = var.cors_origins   # updated after first apply with real CF domain
    aws_region                = var.aws_region
  })
}
