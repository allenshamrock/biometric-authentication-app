# ── RDS Subnet Group ──────────────────────────────────────────────────────────
# RDS requires a subnet group spanning at least two AZs for Multi-AZ support
resource "aws_db_subnet_group" "main" {
  name       = "${var.app_name}-db-subnet-group"
  subnet_ids = [aws_subnet.private_a.id, aws_subnet.private_b.id]
  tags       = { Name = "${var.app_name}-db-subnet-group" }
}

# ── RDS PostgreSQL ─────────────────────────────────────────────────────────────
# Sits in private subnets — not reachable from the internet.
# Lambda connects via its VPC config + security group rules.
resource "aws_db_instance" "postgres" {
  identifier = "${var.app_name}-db"

  # Engine
  engine         = "postgres"
  engine_version = "15.8"
  instance_class = "db.t4g.micro"   # cheapest Graviton instance (~$15/month)

  # Database
  db_name  = "biometric_auth"
  username = var.db_username
  password = var.db_password

  # Storage
  allocated_storage     = 20
  max_allocated_storage = 100   # auto-scales up to 100 GB if needed
  storage_type          = "gp3"
  storage_encrypted     = true

  # Network — private subnet only, no public IP
  db_subnet_group_name   = aws_db_subnet_group.main.name
  vpc_security_group_ids = [aws_security_group.rds.id]
  publicly_accessible    = false

  # Availability — Multi-AZ gives automatic failover
  multi_az = true

  # Backups
  backup_retention_period = 7
  backup_window           = "03:00-04:00"
  maintenance_window      = "Mon:04:00-Mon:05:00"

  # Safety — prevents accidental destruction via terraform destroy
  # Set to false temporarily if you need to tear down during dev/test
  deletion_protection       = true
  skip_final_snapshot       = false
  final_snapshot_identifier = "${var.app_name}-final-snapshot"

  tags = { Name = "${var.app_name}-postgres" }
}
