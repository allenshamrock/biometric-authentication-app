<p align="center">
  <img width="120" height="140" alt="logo" src="https://github.com/user-attachments/assets/39b50fb5-92e6-4f8d-a674-85dddbd123fd"/>
</p>

<h1 align="center">Biometric Authentication App</h1>

<p align="center">
  A production-grade, serverless biometric authentication system powered by AWS Rekognition facial recognition, fully managed with Terraform infrastructure-as-code, and deployed via GitHub Actions CI/CD.
</p>

<p align="center">
  <img src="https://img.shields.io/badge/AWS-Cloud-orange?logo=amazon-aws&logoColor=white"/>
  <img src="https://img.shields.io/badge/Amazon%20Rekognition-AI-teal?logo=amazon-aws"/>
  <img src="https://img.shields.io/badge/AWS%20Lambda-Serverless-orange?logo=aws-lambda"/>
  <img src="https://img.shields.io/badge/Amazon%20RDS-PostgreSQL-blue?logo=amazon-rds"/>
  <img src="https://img.shields.io/badge/CloudFront-CDN-orange?logo=amazon-aws"/>
  <img src="https://img.shields.io/badge/AWS%20WAF-Security-red?logo=amazon-aws"/>
  <img src="https://img.shields.io/badge/Terraform-IaC-623CE4?logo=terraform&logoColor=white"/>
  <img src="https://img.shields.io/badge/GitHub%20Actions-CI%2FCD-blue?logo=github-actions"/>
  <img src="https://img.shields.io/badge/Python-3.11-blue?logo=python"/>
  <img src="https://img.shields.io/badge/FastAPI-Backend-009688?logo=fastapi"/>
  <img src="https://img.shields.io/badge/React-Frontend-61DAFB?logo=react"/>
  <img src="https://img.shields.io/badge/PostgreSQL-Database-blue?logo=postgresql"/>
</p>

---

## Overview

Users sign up with email and password, then optionally activate face login. On subsequent visits they can authenticate instantly with their face — no password needed. If face recognition fails, password login is offered as a fallback.

All secrets are stored in AWS Secrets Manager. No credentials are stored in environment variables or source code. The entire infrastructure is defined as code with Terraform and deployed automatically on every `git push` via GitHub Actions.

---

## Architecture

![Architecture](screenshot/Architecture.png)

The diagram above shows the full request lifecycle:

- **Users (Browser)** hit **CloudFront**, which acts as both CDN and the WAF entry point
- **AWS WAF** sits in front of CloudFront applying managed rule sets (SQLi, XSS, rate limiting)
- Static frontend assets are served from **S3** via CloudFront
- API requests (`/auth/*`, `/users/*`, `/biometric/*`) are routed through **API Gateway** to **Lambda**
- **Lambda** runs the FastAPI backend inside a private VPC subnet
- Lambda reaches **Amazon Rekognition** and **Secrets Manager** via **VPC Endpoints** (PrivateLink) — traffic never leaves the AWS backbone
- User data is stored in **Amazon RDS PostgreSQL** in a private subnet
- All application logs flow to **CloudWatch Logs**
- The developer pushes code to **GitHub**, which triggers **GitHub Actions** CI/CD to build and deploy
- All infrastructure is managed as code via **Terraform**

---

## Tech Stack

| Layer | Technology |
|---|---|
| Frontend | React + TypeScript + Vite + Tailwind CSS |
| Backend | Python 3.11 + FastAPI + Mangum (Lambda adapter) |
| Authentication | JWT (HS256) + bcrypt password hashing |
| Face AI | Amazon Rekognition (face collection + search) |
| Database | Amazon RDS PostgreSQL 15 (private subnet) |
| Serverless | AWS Lambda (1024 MB, 30s timeout) |
| API | Amazon API Gateway HTTP API |
| CDN | Amazon CloudFront (PriceClass_100) |
| Security | AWS WAF (managed rules + rate limiting) |
| Secrets | AWS Secrets Manager (two secrets, no env vars) |
| Networking | VPC + private subnets + VPC Endpoints (PrivateLink) |
| IaC | Terraform >= 1.6 + S3 remote state |
| CI/CD | GitHub Actions |

---

## Project Structure

```
.
├── app/                          # FastAPI backend (Lambda handler)
│   ├── main.py                   # Routes and Lambda entry point
│   ├── config.py                 # Settings + Secrets Manager integration
│   ├── database.py               # SQLAlchemy engine and session
│   ├── models.py                 # ORM models (User, FaceEnrollment)
│   ├── requirements.txt          # Python dependencies
│   └── utils/
│       ├── auth.py               # JWT creation + bcrypt password hashing
│       └── rekognition_service.py # Rekognition face operations
│
├── frontend/                     # React TypeScript single-page app
│   ├── src/
│   │   ├── App.tsx               # Main component (signup, login, enroll, dashboard)
│   │   ├── api.ts                # Axios client with JWT interceptor
│   │   └── hooks/
│   │       └── useWebcam.ts      # Webcam capture hook
│   └── package.json
│
├── terraform/                    # All AWS infrastructure as code
│   ├── main.tf                   # Provider, backend, Rekognition collection, CloudWatch
│   ├── variables.tf              # Input variables
│   ├── outputs.tf                # Output values (URLs, bucket names, IDs)
│   ├── vpc.tf                    # VPC, subnets, security groups, VPC endpoints
│   ├── lambda.tf                 # Lambda function + S3 deploy bucket
│   ├── rds.tf                    # RDS PostgreSQL instance
│   ├── apigateway.tf             # HTTP API, stage, throttling, logging
│   ├── cloudfront.tf             # CloudFront distribution + S3 frontend bucket
│   ├── iam.tf                    # Lambda execution role and least-privilege policies
│   ├── secrets.tf                # Secrets Manager secrets
│   └── waf.tf                    # WAF Web ACL (managed rules + rate limiting)
│
└── .github/workflows/
    └── deploy.yml                # CI/CD pipeline
```

---

## API Endpoints

| Method | Path | Auth | Description |
|---|---|---|---|
| `GET` | `/health` | None | Health check |
| `POST` | `/auth/signup` | None | Register with email and password |
| `POST` | `/auth/login` | None | Login with email and password |
| `POST` | `/auth/biometric/enroll` | JWT | Enroll face (base64 image) |
| `POST` | `/auth/biometric/login` | None | Authenticate with face |
| `GET` | `/users/profile` | JWT | Get authenticated user profile |

---

## Security

| Control | Implementation |
|---|---|
| Secrets management | AWS Secrets Manager — no credentials in env vars or code |
| Network isolation | Lambda and RDS in private subnets, no internet gateway |
| VPC Endpoints | PrivateLink for Rekognition and Secrets Manager |
| IAM least privilege | Lambda role scoped to exact actions and resources |
| WAF | AWS Managed Rules (Common, SQLi, Known Bad Inputs) + rate limiting (100 req/5 min per IP) |
| Password hashing | bcrypt |
| Authentication | JWT (HS256) |
| Encryption | TLS in transit, AES-256 at rest (RDS, S3, Secrets Manager) |

---

## Local Development

### Prerequisites

- Python 3.10+
- Node.js 18+
- AWS CLI configured (`aws configure`)
- Terraform >= 1.6

### Backend

```bash
cd app
python3 -m venv .venv
source .venv/bin/activate
pip install -r requirements.txt
pip install python-dotenv
```

Create `app/.env`:

```env
DATABASE_URL=sqlite:///./local.db
SECRET_KEY=local-dev-secret-key-minimum-32-characters
CORS_ORIGINS=http://localhost:5173,http://127.0.0.1:5173
AWS_REGION=us-east-1
REKOGNITION_COLLECTION_ID=biometric_auth_faces
```

```bash
# Run from project root
uvicorn app.main:app --reload

# API docs available at:
# http://localhost:8000/docs
```

### Frontend

```bash
cd frontend
npm install
```

Create `frontend/.env`:

```env
VITE_API_BASE_URL=http://localhost:8000
```

```bash
npm run dev
# App available at http://localhost:5173
```

---

## AWS Deployment

### 1. Bootstrap Remote State (one-time)

```bash
# Create S3 state bucket (name must be globally unique)
aws s3 mb s3://your-tfstate-bucket --region us-east-1

aws s3api put-bucket-versioning \
  --bucket your-tfstate-bucket \
  --versioning-configuration Status=Enabled
```

Update `terraform/main.tf` backend block with your bucket name.

### 2. Configure Variables

Create `terraform/terraform.tfvars` (gitignored — never commit):

```hcl
db_password  = "YourStrongPassword123!"
secret_key   = "run: python3 -c \"import secrets; print(secrets.token_hex(32))\""
cors_origins = "http://localhost:5173"
```

### 3. Apply Infrastructure

```bash
cd terraform
terraform init
terraform plan
terraform apply   # takes 5-10 minutes (RDS is slow)
```

Note all outputs — you'll need them:

```
cloudfront_domain          = "https://dXXXXXX.cloudfront.net"
api_url                    = "https://XXXX.execute-api.us-east-1.amazonaws.com"
deploy_bucket              = "biometric-auth-deploy-XXXX"
frontend_bucket            = "biometric-auth-frontend-XXXX"
cloudfront_distribution_id = "EXXXXXXXXX"
```

### 4. Update Secrets Manager

```bash
# Database secret
aws secretsmanager put-secret-value \
  --secret-id biometric-auth/database \
  --secret-string "{\"database_url\": \"postgresql://biometric_user:PASSWORD@RDS_ENDPOINT/biometric_auth?sslmode=require\"}" \
  --region us-east-1

# App secret
aws secretsmanager put-secret-value \
  --secret-id biometric-auth/app \
  --secret-string "{\"secret_key\": \"YOUR_SECRET_KEY\", \"rekognition_collection_id\": \"biometric_auth_faces\", \"cors_origins\": \"YOUR_CLOUDFRONT_DOMAIN\", \"aws_region\": \"us-east-1\"}" \
  --region us-east-1
```

### 5. Deploy Lambda

```bash
cd /path/to/project

mkdir package
pip install -r app/requirements.txt \
  --platform manylinux2014_x86_64 \
  --python-version 3.11 \
  --target ./package \
  --only-binary=:all:

mkdir package/app
cp app/main.py app/config.py app/database.py app/models.py package/app/
cp -r app/utils/ package/app/utils/
touch package/app/__init__.py

cd package && zip -r ../lambda.zip . && cd ..

aws s3 cp lambda.zip s3://YOUR_DEPLOY_BUCKET/lambda.zip

aws lambda update-function-code \
  --function-name biometric-auth \
  --s3-bucket YOUR_DEPLOY_BUCKET \
  --s3-key lambda.zip \
  --region us-east-1
```

### 6. Run DB Migrations

```bash
aws lambda invoke \
  --function-name biometric-auth \
  --payload '{"action": "migrate"}' \
  --cli-binary-format raw-in-base64-out \
  --region us-east-1 \
  /tmp/migrate.json && cat /tmp/migrate.json

# Expected: {"success": true, "message": "Migration complete"}
```

### 7. Deploy Frontend

```bash
cd frontend
echo "VITE_API_BASE_URL=https://YOUR_CLOUDFRONT_DOMAIN" > .env.production
npm run build

aws s3 sync dist/ s3://YOUR_FRONTEND_BUCKET --delete

aws cloudfront create-invalidation \
  --distribution-id YOUR_DISTRIBUTION_ID \
  --paths "/*"
```

Open `https://YOUR_CLOUDFRONT_DOMAIN` in your browser.

---

## CI/CD with GitHub Actions

Every `git push origin main` automatically:

1. Installs Python dependencies with Linux-compatible wheels
2. Packages and uploads Lambda zip to S3
3. Deploys code to Lambda
4. Runs DB migrations via Lambda invoke
5. Builds the React frontend
6. Syncs frontend to S3
7. Invalidates CloudFront cache

Add these secrets in GitHub → Settings → Secrets and variables → Actions:

| Secret | Value |
|---|---|
| `AWS_ACCESS_KEY_ID` | IAM user access key |
| `AWS_SECRET_ACCESS_KEY` | IAM user secret key |
| `DEPLOY_BUCKET` | From Terraform output |
| `FRONTEND_BUCKET` | From Terraform output |
| `CLOUDFRONT_DISTRIBUTION_ID` | From Terraform output |
| `API_URL` | From Terraform output |

---

## Monitoring

```bash
# Tail Lambda logs live
aws logs tail /aws/lambda/biometric-auth --follow

# Check Lambda error rate (last hour)
aws cloudwatch get-metric-statistics \
  --namespace AWS/Lambda \
  --metric-name Errors \
  --dimensions Name=FunctionName,Value=biometric-auth \
  --start-time $(date -u -d '1 hour ago' +%Y-%m-%dT%H:%M:%SZ) \
  --end-time $(date -u +%Y-%m-%dT%H:%M:%SZ) \
  --period 300 \
  --statistics Sum

# Invalidate CloudFront cache manually
aws cloudfront create-invalidation \
  --distribution-id YOUR_DISTRIBUTION_ID \
  --paths "/*"
```

---

## Estimated Cost

| Service | Monthly (~10k logins) |
|---|---|
| Lambda | ~$0.50 |
| RDS db.t4g.micro (Multi-AZ) | ~$30.00 |
| Amazon Rekognition | ~$1.00 |
| CloudFront | ~$1.00 |
| Secrets Manager | ~$0.80 |
| VPC Endpoints (x2) | ~$0.00 (free tier) |
| **Total** | **~$33/month** |

> To avoid charges during development, run `terraform destroy` when not actively testing. RDS is the main cost driver.

---

## Teardown

```bash
cd terraform
terraform destroy   # destroys ALL infrastructure

# Delete the state bucket manually
aws s3 rb s3://your-tfstate-bucket --force
```

---

## Troubleshooting

| Issue | Cause | Fix |
|---|---|---|
| `DATABASE_URL is empty` | Secrets Manager not being called | Check `AWS_EXECUTION_ENV` is set in Lambda env vars |
| `password authentication failed` | Secret and RDS password out of sync | Reset RDS password via `aws rds modify-db-instance` and update secret |
| `GLIBC_2.28 not found` on Lambda | Wrong platform wheels | Use `--platform manylinux2014_x86_64 --python-version 3.11` |
| `No module named pydantic_core` | Python version mismatch | Package with `--python-version 3.11` to match Lambda runtime |
| CORS errors in browser | CloudFront domain not in `cors_origins` secret | Update `biometric-auth/app` secret with real CloudFront domain |
| Face not detected | Poor lighting or small face | Ensure face fills at least 30% of the frame |
<<<<<<< HEAD
| 500 on cold start | DB connection timeout | Check VPC endpoint routing and security group rules |
=======
| 500 on cold start | DB connection timeout | Check VPC endpoint routing and security group rules |
>>>>>>> 8a45687c6a791497c46d61b52aa33cbce4adbfa0
