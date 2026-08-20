# ── VPC ───────────────────────────────────────────────────────────────────────
# Lambda and RDS live in private subnets — no internet gateway, no public IPs.
# They reach Rekognition and Secrets Manager via VPC Endpoints (PrivateLink),
# so traffic never leaves the AWS backbone.
resource "aws_vpc" "main" {
  cidr_block           = "10.0.0.0/16"
  enable_dns_support   = true
  enable_dns_hostnames = true   # required for VPC Endpoint private DNS resolution
  tags                 = { Name = "${var.app_name}-vpc" }
}

# ── Private Subnets ───────────────────────────────────────────────────────────
# Two AZs: required for RDS Multi-AZ and for VPC Interface Endpoints
resource "aws_subnet" "private_a" {
  vpc_id            = aws_vpc.main.id
  cidr_block        = "10.0.1.0/24"
  availability_zone = "${var.aws_region}a"
  tags              = { Name = "${var.app_name}-private-a" }
}

resource "aws_subnet" "private_b" {
  vpc_id            = aws_vpc.main.id
  cidr_block        = "10.0.2.0/24"
  availability_zone = "${var.aws_region}b"
  tags              = { Name = "${var.app_name}-private-b" }
}

# ── Security Group: Lambda ─────────────────────────────────────────────────────
# Outbound only — Lambda initiates all connections (to RDS and VPC Endpoints)
resource "aws_security_group" "lambda" {
  name        = "${var.app_name}-lambda-sg"
  description = "Lambda — outbound to RDS and VPC Endpoints only"
  vpc_id      = aws_vpc.main.id

  egress {
    description = "HTTPS to VPC Endpoints (Rekognition, Secrets Manager)"
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["10.0.0.0/16"]
  }

  tags = { Name = "${var.app_name}-lambda-sg" }
}

# ── Security Group: RDS ───────────────────────────────────────────────────────
resource "aws_security_group" "rds" {
  name        = "${var.app_name}-rds-sg"
  description = "RDS PostgreSQL — accepts connections from Lambda SG only"
  vpc_id      = aws_vpc.main.id
  tags        = { Name = "${var.app_name}-rds-sg" }
}

# ── Security Group: VPC Endpoints ─────────────────────────────────────────────
resource "aws_security_group" "vpc_endpoints" {
  name        = "${var.app_name}-vpce-sg"
  description = "VPC Interface Endpoints — accept HTTPS from Lambda SG only"
  vpc_id      = aws_vpc.main.id

  ingress {
    description     = "HTTPS from Lambda"
    from_port       = 443
    to_port         = 443
    protocol        = "tcp"
    security_groups = [aws_security_group.lambda.id]
  }

  tags = { Name = "${var.app_name}-vpce-sg" }
}

# ── Cross-SG rules (extracted to avoid circular dependency) ───────────────────
# Lambda → RDS (egress from Lambda SG)
resource "aws_security_group_rule" "lambda_to_rds" {
  type                     = "egress"
  description              = "PostgreSQL egress to RDS"
  from_port                = 5432
  to_port                  = 5432
  protocol                 = "tcp"
  security_group_id        = aws_security_group.lambda.id
  source_security_group_id = aws_security_group.rds.id
}

# RDS ← Lambda (ingress on RDS SG)
resource "aws_security_group_rule" "rds_from_lambda" {
  type                     = "ingress"
  description              = "PostgreSQL ingress from Lambda"
  from_port                = 5432
  to_port                  = 5432
  protocol                 = "tcp"
  security_group_id        = aws_security_group.rds.id
  source_security_group_id = aws_security_group.lambda.id
}

# ── VPC Endpoints (PrivateLink) ───────────────────────────────────────────────
# Lambda calls Rekognition and Secrets Manager without leaving the AWS network.
# This is both faster and more secure than routing through a NAT Gateway.

resource "aws_vpc_endpoint" "rekognition" {
  vpc_id              = aws_vpc.main.id
  service_name        = "com.amazonaws.${var.aws_region}.rekognition"
  vpc_endpoint_type   = "Interface"
  subnet_ids          = [aws_subnet.private_a.id, aws_subnet.private_b.id]
  security_group_ids  = [aws_security_group.vpc_endpoints.id]
  private_dns_enabled = true   # so boto3 resolves rekognition.us-east-1.amazonaws.com to private IP
  tags                = { Name = "${var.app_name}-rekognition-endpoint" }
}

resource "aws_vpc_endpoint" "secretsmanager" {
  vpc_id              = aws_vpc.main.id
  service_name        = "com.amazonaws.${var.aws_region}.secretsmanager"
  vpc_endpoint_type   = "Interface"
  subnet_ids          = [aws_subnet.private_a.id, aws_subnet.private_b.id]
  security_group_ids  = [aws_security_group.vpc_endpoints.id]
  private_dns_enabled = true
  tags                = { Name = "${var.app_name}-secretsmanager-endpoint" }
}
