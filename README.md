# ECS Deployment with Terraform and GitHub Actions

A complete, production-ready template for deploying containerized applications to AWS ECS using Terraform and GitHub Actions with OIDC authentication.

## 🎯 Features

### Infrastructure
- ✅ **VPC with Public and Private Subnets** - Multi-AZ deployment
- ✅ **Application Load Balancer** - In public subnets
- ✅ **ECS Fargate Cluster** - In private subnets
- ✅ **RDS PostgreSQL** - In isolated database subnets
- ✅ **ECR Repository** - For container images
- ✅ **Secrets Manager** - Secure database credentials
- ✅ **CloudWatch Logs** - Application logging
- ✅ **Auto Scaling** - CPU and memory-based scaling (optional)

### Security
- 🔐 **AWS OIDC for GitHub Actions** - No long-lived credentials
- 🔐 **Secrets Manager** - Database passwords automatically generated and stored
- 🔐 **Private Subnets** - ECS tasks and RDS isolated from internet
- 🔐 **Security Groups** - Proper network segmentation
- 🔐 **Image Scanning** - Vulnerability scanning on ECR push

### CI/CD
- 🚀 **Two-Stage Deployment**
  1. Infrastructure deployment (Terraform)
  2. Application build and deployment (Docker + ECS)
- 🚀 **Automated Docker Builds** - Multi-stage builds for optimization
- 🚀 **Zero-Downtime Deployments** - Rolling updates
- 🚀 **PR Preview** - Terraform plans in pull request comments

## 📁 Project Structure

```
.
├── .github/
│   └── workflows/
│       ├── deploy-infrastructure.yml   # Terraform deployment
│       └── build-deploy-app.yml        # Application deployment
├── app/
│   ├── Dockerfile                      # Application container
│   ├── index.js                        # Hello World app
│   ├── package.json
│   └── .dockerignore
└── terraform/
    ├── modules/
    │   ├── vpc/                        # VPC module
    │   ├── ecr/                        # ECR module
    │   ├── alb/                        # Load balancer module
    │   ├── ecs/                        # ECS module
    │   └── rds/                        # RDS module
    └── environments/
        └── dev/                        # Development environment
            ├── main.tf
            ├── variables.tf
            └── outputs.tf
```

## 🚀 Quick Start

### Prerequisites

1. **AWS Account** with appropriate permissions
2. **GitHub Repository** for your code
3. **Terraform** installed locally (for testing)
4. **AWS CLI** installed and configured

### Step 1: Set Up AWS OIDC Provider

Run this once per AWS account:

```bash
# Create OIDC provider
aws iam create-open-id-connect-provider \
  --url https://token.actions.githubusercontent.com \
  --client-id-list sts.amazonaws.com \
  --thumbprint-list 6938fd4d98bab03faadb97b34396831e3780aea1
```

### Step 2: Create IAM Role for GitHub Actions

Create trust policy file `github-trust-policy.json`:

```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Principal": {
        "Federated": "arn:aws:iam::YOUR_ACCOUNT_ID:oidc-provider/token.actions.githubusercontent.com"
      },
      "Action": "sts:AssumeRoleWithWebIdentity",
      "Condition": {
        "StringEquals": {
          "token.actions.githubusercontent.com:aud": "sts.amazonaws.com"
        },
        "StringLike": {
          "token.actions.githubusercontent.com:sub": "repo:YOUR_ORG/YOUR_REPO:*"
        }
      }
    }
  ]
}
```

Create the role and attach policies:

```bash
# Create role
aws iam create-role \
  --role-name GitHubActionsDeployRole \
  --assume-role-policy-document file://github-trust-policy.json

# Attach administrator access (or create custom policy with minimal permissions)
aws iam attach-role-policy \
  --role-name GitHubActionsDeployRole \
  --policy-arn arn:aws:iam::aws:policy/AdministratorAccess
```

**Note:** For production, use a custom policy with minimal required permissions instead of AdministratorAccess.

### Step 3: Configure GitHub Secrets

Add these secrets to your GitHub repository (`Settings → Secrets → Actions`):

| Secret Name | Value | Description |
|-------------|-------|-------------|
| `AWS_ROLE_TO_ASSUME` | `arn:aws:iam::YOUR_ACCOUNT_ID:role/GitHubActionsDeployRole` | IAM role ARN |

### Step 4: Customize Configuration

Edit `terraform/environments/dev/variables.tf`:

```hcl
variable "project_name" {
  default = "myapp"  # Change this to your project name
}

variable "aws_region" {
  default = "us-east-1"  # Change to your preferred region
}
```

### Step 5: Deploy Infrastructure

```bash
# Push to main branch to trigger deployment
git add .
git commit -m "Initial infrastructure setup"
git push origin main
```

This will:
1. Run Terraform to create all infrastructure
2. Create ECR repository
3. Set up VPC, subnets, ALB, ECS cluster, and RDS database
4. Generate and store database credentials in Secrets Manager

### Step 6: Deploy Application

After infrastructure is deployed, the application workflow will automatically:
1. Build the Docker image
2. Push to ECR
3. Update ECS task definition
4. Deploy new version to ECS

## 🔍 Accessing Your Application

After deployment completes:

1. **Get the ALB URL:**
```bash
cd terraform/environments/dev
terraform output alb_url
```

2. **Access your application:**
```bash
curl http://YOUR_ALB_DNS_NAME/
```

Expected response:
```json
{
  "message": "Hello World from ECS!",
  "environment": "development",
  "timestamp": "2024-02-13T12:00:00.000Z",
  "database": {
    "connected": true,
    "host": "myapp-db.xxx.us-east-1.rds.amazonaws.com"
  }
}
```

3. **Test database info endpoint:**
```bash
curl http://YOUR_ALB_DNS_NAME/db-info
```

## 🗄️ Database Access

Database credentials are automatically generated and stored in AWS Secrets Manager.

### Retrieve Database Credentials

```bash
# Get secret ARN
cd terraform/environments/dev
terraform output db_secret_arn

# Retrieve credentials
aws secretsmanager get-secret-value \
  --secret-id $(terraform output -raw db_secret_name) \
  --query SecretString \
  --output text | jq .
```

Output:
```json
{
  "username": "dbadmin",
  "password": "auto-generated-password",
  "engine": "postgres",
  "host": "myapp-db.xxx.us-east-1.rds.amazonaws.com",
  "port": 5432,
  "dbname": "appdb"
}
```

### Connect to RDS

From an EC2 instance in the same VPC or via bastion host:

```bash
psql -h YOUR_DB_HOST -U dbadmin -d appdb
```

## 📊 Monitoring

### CloudWatch Logs

View ECS task logs:
```bash
aws logs tail /ecs/myapp --follow
```

### ECS Service Status

```bash
aws ecs describe-services \
  --cluster myapp-cluster \
  --services myapp-service
```

### RDS Status

```bash
aws rds describe-db-instances \
  --db-instance-identifier myapp-db
```

## 🔧 Configuration Options

### Enable Auto Scaling

Edit `terraform/environments/dev/variables.tf`:

```hcl
variable "enable_autoscaling" {
  default = true
}

variable "min_capacity" {
  default = 1
}

variable "max_capacity" {
  default = 10
}
```

### Enable Multi-AZ RDS

```hcl
variable "rds_multi_az" {
  default = true
}
```

### Adjust Task Resources

```hcl
variable "task_cpu" {
  default = 512  # 0.5 vCPU
}

variable "task_memory" {
  default = 1024  # 1 GB
}
```

## 🚨 Cost Optimization

### Development/Testing
- Use `db.t3.micro` for RDS (Free Tier eligible)
- Single NAT Gateway: Set `enable_nat_gateway = true` with 1 AZ
- Disable Multi-AZ RDS: `rds_multi_az = false`
- Use minimal ECS task sizes: CPU 256, Memory 512

### Production
- Use larger RDS instances
- Enable Multi-AZ: `rds_multi_az = true`
- NAT Gateway per AZ for high availability
- Enable auto-scaling
- Enable deletion protection

## 🔄 Updating Your Application

1. Make changes to `app/` directory
2. Commit and push:
```bash
git add app/
git commit -m "Update application"
git push origin main
```

The `build-deploy-app.yml` workflow will automatically:
- Build new Docker image
- Push to ECR
- Update ECS service
- Perform rolling deployment

## 🗑️ Cleanup

To destroy all resources:

```bash
cd terraform/environments/dev
terraform destroy
```

**Warning:** This will delete:
- All infrastructure
- ECR images (if repository policy allows)
- RDS database (unless deletion protection is enabled)
- Secrets in Secrets Manager (after recovery period)

## 📚 Advanced Topics

### Using Terraform Backend

For team collaboration, use S3 backend:

1. Create S3 bucket and DynamoDB table:
```bash
aws s3api create-bucket \
  --bucket your-terraform-state-bucket \
  --region us-east-1

aws dynamodb create-table \
  --table-name terraform-state-lock \
  --attribute-definitions AttributeName=LockID,AttributeType=S \
  --key-schema AttributeName=LockID,KeyType=HASH \
  --billing-mode PAY_PER_REQUEST
```

2. Uncomment backend configuration in `terraform/environments/dev/main.tf`

3. Initialize:
```bash
terraform init -migrate-state
```

### Custom Domain

1. Create ACM certificate
2. Uncomment HTTPS listener in `terraform/modules/alb/main.tf`
3. Add Route53 record pointing to ALB

### Multiple Environments

Copy `terraform/environments/dev` to `terraform/environments/prod`:

```bash
cp -r terraform/environments/dev terraform/environments/prod
```

Update variables and create separate GitHub workflow for production.

## 🐛 Troubleshooting

### ECS Tasks Not Starting

Check CloudWatch logs:
```bash
aws logs tail /ecs/myapp --follow
```

Common issues:
- Image pull errors (check ECR permissions)
- Port conflicts
- Health check failures

### Database Connection Issues

1. Verify security group rules
2. Check secrets in Secrets Manager
3. Ensure ECS tasks are in correct subnets
4. Verify RDS endpoint is accessible from ECS subnets

### Terraform State Lock

If terraform is stuck:
```bash
# Force unlock (use with caution)
terraform force-unlock LOCK_ID
```

## 📞 Support

For issues or questions:
1. Check CloudWatch logs
2. Review GitHub Actions workflow runs
3. Verify AWS console for resource status

## 📄 License

This template is provided as-is for use within your organization.

---

**Created by:** DevOps Team  
**Last Updated:** February 2026
