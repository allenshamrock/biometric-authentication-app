# ── Lambda Execution Role ──────────────────────────────────────────────────────
resource "aws_iam_role" "lambda" {
  name = "${var.app_name}-lambda-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Service = "lambda.amazonaws.com" }
      Action    = "sts:AssumeRole"
    }]
  })

  tags = { Name = "${var.app_name}-lambda-role" }
}

# ── Policy 1: VPC access (create/delete ENIs for private subnet placement) ─────
# AWS managed policy — required for Lambda to run inside a VPC
resource "aws_iam_role_policy_attachment" "lambda_vpc" {
  role       = aws_iam_role.lambda.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSLambdaVPCAccessExecutionRole"
}

# ── Policy 2: Rekognition ─────────────────────────────────────────────────────
# Scoped to your specific collection for Index/Search/Delete.
# DetectFaces requires Resource: "*" (AWS limitation — no collection ARN supported)
resource "aws_iam_role_policy" "lambda_rekognition" {
  name = "${var.app_name}-rekognition-policy"
  role = aws_iam_role.lambda.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "RekognitionCollectionActions"
        Effect = "Allow"
        Action = [
          "rekognition:IndexFaces",
          "rekognition:SearchFacesByImage",
          "rekognition:DeleteFaces",
          "rekognition:CreateCollection",   # needed by ensure_collection_exists()
          "rekognition:ListCollections",
        ]
        # Scoped to your collection only
        Resource = "arn:aws:rekognition:${var.aws_region}:*:collection/${var.rekognition_collection_id}"
      },
      {
        Sid      = "RekognitionDetectFaces"
        Effect   = "Allow"
        Action   = ["rekognition:DetectFaces"]
        Resource = "*"   # DetectFaces has no collection ARN — AWS requires *
      }
    ]
  })
}

# ── Policy 3: Secrets Manager ─────────────────────────────────────────────────
# Scoped to only the two secrets this app uses
resource "aws_iam_role_policy" "lambda_secrets" {
  name = "${var.app_name}-secrets-policy"
  role = aws_iam_role.lambda.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Sid    = "SecretsManagerAccess"
      Effect = "Allow"
      Action = ["secretsmanager:GetSecretValue"]
      Resource = [
        aws_secretsmanager_secret.database.arn,
        aws_secretsmanager_secret.app.arn,
      ]
    }]
  })
}

# ── Policy 4: CloudWatch Logs ──────────────────────────────────────────────────
resource "aws_iam_role_policy" "lambda_logs" {
  name = "${var.app_name}-logs-policy"
  role = aws_iam_role.lambda.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Sid    = "CloudWatchLogs"
      Effect = "Allow"
      Action = [
        "logs:CreateLogGroup",
        "logs:CreateLogStream",
        "logs:PutLogEvents",
      ]
      Resource = "arn:aws:logs:${var.aws_region}:*:log-group:/aws/lambda/${var.app_name}:*"
    }]
  })
}
