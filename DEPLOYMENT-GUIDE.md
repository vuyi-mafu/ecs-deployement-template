# Deployment Guide

Step-by-step guide to deploy the ECS infrastructure and application using GitHub Actions and Terraform.

## Prerequisites Checklist

- [ ] AWS Account with admin access
- [ ] GitHub repository created
- [ ] AWS CLI installed and configured locally
- [ ] Terraform installed locally (for testing)
- [ ] Basic understanding of AWS services (VPC, ECS, RDS)

## Part 1: AWS Setup

### 1.1 Create OIDC Provider

This allows GitHub Actions to authenticate with AWS without storing credentials.

```bash
aws iam create-open-id-connect-provider \
  --url https://token.actions.githubusercontent.com \
  --client-id-list sts.amazonaws.com \
  --thumbprint-list 6938fd4d98bab03faadb97b34396831e3780aea1
```

Verify creation:
```bash
aws iam list-open-id-connect-providers
```

### 1.2 Create IAM Role for GitHub Actions

First, create the trust policy. Replace `YOUR_ACCOUNT_ID`, `YOUR_ORG`, and `YOUR_REPO`:

**File: github-trust-policy.json**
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

Create the role:
```bash
aws iam create-role \
  --role-name GitHubActionsDeployRole \
  --assume-role-policy-document file://github-trust-policy.json \
  --description "Role for GitHub Actions to deploy to AWS"
```

### 1.3 Attach Permissions to Role

For quick setup (not recommended for production):
```bash
aws iam attach-role-policy \
  --role-name GitHubActionsDeployRole \
  --policy-arn arn:aws:iam::aws:policy/AdministratorAccess
```

For production, create a custom policy with minimal permissions:

**File: github-deploy-policy.json**
```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Action": [
        "ec2:*",
        "ecs:*",
        "ecr:*",
        "elasticloadbalancing:*",
        "rds:*",
        "secretsmanager:*",
        "logs:*",
        "iam:*",
        "application-autoscaling:*",
        "cloudwatch:*"
      ],
      "Resource": "*"
    }
  ]
}
```

```bash
aws iam create-policy \
  --policy-name GitHubActionsDeployPolicy \
  --policy-document file://github-deploy-policy.json

aws iam attach-role-policy \
  --role-name GitHubActionsDeployRole \
  --policy-arn arn:aws:iam::YOUR_ACCOUNT_ID:policy/GitHubActionsDeployPolicy
```

### 1.4 Get Role ARN

```bash
aws iam get-role --role-name GitHubActionsDeployRole --query 'Role.Arn' --output text
```

Save this ARN - you'll need it for GitHub secrets.

## Part 2: GitHub Setup

### 2.1 Create Repository

If not already created:
```bash
git init
git remote add origin https://github.com/YOUR_ORG/YOUR_REPO.git
```

### 2.2 Configure GitHub Secrets

Go to your repository on GitHub:
1. Click `Settings`
2. Navigate to `Secrets and variables` → `Actions`
3. Click `New repository secret`

Add the following secret:

| Secret Name | Value |
|-------------|-------|
| `AWS_ROLE_TO_ASSUME` | ARN from step 1.4 (e.g., `arn:aws:iam::123456789012:role/GitHubActionsDeployRole`) |

### 2.3 Optional Secrets

If you prefer not to read from Terraform outputs, you can also set:

| Secret Name | Value | Purpose |
|-------------|-------|---------|
| `ECR_REPOSITORY_URL` | Your ECR URL | Override for ECR repository |
| `ECS_CLUSTER_NAME` | Cluster name | Override for ECS cluster |
| `ECS_SERVICE_NAME` | Service name | Override for ECS service |

## Part 3: Configure Your Deployment

### 3.1 Customize Terraform Variables

Edit `terraform/environments/dev/variables.tf`:

```hcl
variable "project_name" {
  default = "myapp"  # Change to your project name
}

variable "aws_region" {
  default = "us-east-1"  # Change to your preferred region
}

variable "ecr_repository_name" {
  default = "myapp"  # Should match project_name
}
```

### 3.2 Review Default Configuration

Check other variables in `variables.tf`:
- VPC CIDR ranges
- RDS instance size
- ECS task resources
- Auto-scaling settings

### 3.3 Create terraform.tfvars (Optional)

```bash
cd terraform/environments/dev
cp terraform.tfvars.example terraform.tfvars
# Edit terraform.tfvars with your values
```

## Part 4: Deploy Infrastructure

### 4.1 Test Terraform Locally (Optional but Recommended)

```bash
cd terraform/environments/dev

# Initialize Terraform
terraform init

# Validate configuration
terraform validate

# Plan deployment
terraform plan

# If everything looks good, apply
terraform apply
```

### 4.2 Deploy via GitHub Actions

Commit and push your code:

```bash
git add .
git commit -m "Initial infrastructure setup"
git push origin main
```

This will trigger the `deploy-infrastructure.yml` workflow.

### 4.3 Monitor Deployment

1. Go to GitHub → Actions tab
2. Click on the running workflow
3. Watch the Terraform plan and apply steps
4. Deployment takes approximately 10-15 minutes (RDS takes the longest)

### 4.4 Verify Infrastructure

After deployment completes, check the outputs:

```bash
cd terraform/environments/dev
terraform output
```

You should see:
- VPC ID
- ECR repository URL
- ALB DNS name
- ECS cluster and service names
- RDS endpoint
- Database secret ARN

## Part 5: Deploy Application

### 5.1 Automatic Deployment

The application deployment happens automatically after infrastructure is created. The `build-deploy-app.yml` workflow:

1. Builds the Docker image from `app/` directory
2. Pushes to ECR
3. Updates ECS task definition
4. Deploys to ECS service

### 5.2 Manual Deployment

To manually trigger application deployment:

1. Go to GitHub → Actions
2. Select "Build and Deploy Application" workflow
3. Click "Run workflow"
4. Select branch and click "Run workflow"

### 5.3 Monitor Application Deployment

Watch the GitHub Actions workflow:
1. Build and push Docker image (~2-3 minutes)
2. Deploy to ECS (~2-3 minutes)
3. Wait for service stability (~1 minute)

## Part 6: Verify Deployment

### 6.1 Get Application URL

```bash
cd terraform/environments/dev
terraform output alb_url
```

Or from AWS Console:
1. Go to EC2 → Load Balancers
2. Find your ALB
3. Copy the DNS name

### 6.2 Test Application

```bash
# Test health endpoint
curl http://YOUR_ALB_DNS/health

# Test main endpoint
curl http://YOUR_ALB_DNS/

# Test database info
curl http://YOUR_ALB_DNS/db-info
```

Expected responses:
```json
// Health check
{"status":"healthy"}

// Main endpoint
{
  "message": "Hello World from ECS!",
  "environment": "development",
  "timestamp": "2024-02-13T12:00:00.000Z",
  "database": {
    "connected": true,
    "host": "myapp-db.xxx.us-east-1.rds.amazonaws.com"
  }
}

// Database info
{
  "message": "Database Configuration",
  "host": "myapp-db.xxx.us-east-1.rds.amazonaws.com",
  "database": "appdb",
  "port": 5432,
  "username": "***"
}
```

### 6.3 Check ECS Service

```bash
aws ecs describe-services \
  --cluster myapp-cluster \
  --services myapp-service \
  --query 'services[0].{status:status,running:runningCount,desired:desiredCount}'
```

### 6.4 View Logs

```bash
# Tail logs in real-time
aws logs tail /ecs/myapp --follow

# Get recent logs
aws logs tail /ecs/myapp --since 1h
```

## Part 7: Retrieve Database Credentials

### 7.1 Get Secret ARN

```bash
cd terraform/environments/dev
terraform output db_secret_arn
```

### 7.2 Retrieve Credentials

```bash
aws secretsmanager get-secret-value \
  --secret-id $(terraform output -raw db_secret_name) \
  --query SecretString \
  --output text | jq .
```

### 7.3 Connect to Database

You'll need a bastion host or VPN to connect to RDS (it's in a private subnet).

From a bastion in the same VPC:
```bash
# Get connection details from secret
HOST=$(aws secretsmanager get-secret-value --secret-id YOUR_SECRET_NAME --query SecretString --output text | jq -r .host)
USER=$(aws secretsmanager get-secret-value --secret-id YOUR_SECRET_NAME --query SecretString --output text | jq -r .username)
DB=$(aws secretsmanager get-secret-value --secret-id YOUR_SECRET_NAME --query SecretString --output text | jq -r .dbname)
PASS=$(aws secretsmanager get-secret-value --secret-id YOUR_SECRET_NAME --query SecretString --output text | jq -r .password)

# Connect
PGPASSWORD=$PASS psql -h $HOST -U $USER -d $DB
```

## Part 8: Making Updates

### 8.1 Update Application Code

```bash
# Make changes to app/index.js or other files
vim app/index.js

# Commit and push
git add app/
git commit -m "Update application logic"
git push origin main
```

The `build-deploy-app.yml` workflow will automatically deploy your changes.

### 8.2 Update Infrastructure

```bash
# Make changes to Terraform files
vim terraform/environments/dev/variables.tf

# Commit and push
git add terraform/
git commit -m "Update infrastructure configuration"
git push origin main
```

The `deploy-infrastructure.yml` workflow will plan and apply changes.

### 8.3 Preview Changes (Pull Request)

```bash
# Create feature branch
git checkout -b feature/my-changes

# Make changes and push
git add .
git commit -m "My changes"
git push origin feature/my-changes
```

Create a pull request on GitHub. The workflow will:
- Run `terraform plan`
- Post the plan as a comment on your PR
- You can review before merging

## Part 9: Troubleshooting

### Issue: Terraform Apply Fails

**Check the error message in GitHub Actions logs**

Common issues:
- Insufficient IAM permissions
- Resource name conflicts
- Invalid configuration

**Solution:**
```bash
# Test locally
cd terraform/environments/dev
terraform init
terraform plan
terraform apply
```

### Issue: ECS Tasks Not Starting

**Check CloudWatch logs:**
```bash
aws logs tail /ecs/myapp --follow
```

Common issues:
- Image pull errors (ECR permissions)
- Container crashes (check logs)
- Health check failures

**Solution:**
```bash
# Check ECS service events
aws ecs describe-services \
  --cluster myapp-cluster \
  --services myapp-service \
  --query 'services[0].events[0:5]'
```

### Issue: Cannot Access Application

**Verify ALB is healthy:**
```bash
aws elbv2 describe-target-health \
  --target-group-arn $(aws elbv2 describe-target-groups \
    --names myapp-tg \
    --query 'TargetGroups[0].TargetGroupArn' \
    --output text)
```

**Check security groups:**
- ALB security group allows inbound on port 80
- ECS security group allows inbound from ALB
- RDS security group allows inbound from ECS

### Issue: Database Connection Fails

**Verify:**
1. ECS tasks are in private subnets
2. RDS is in database subnets
3. Security group rules are correct
4. Secrets are properly injected

```bash
# Check task definition
aws ecs describe-task-definition \
  --task-definition myapp-task \
  --query 'taskDefinition.containerDefinitions[0].secrets'
```

## Part 10: Cleanup

### 10.1 Destroy All Resources

```bash
cd terraform/environments/dev
terraform destroy
```

Review the plan carefully, then type `yes` to confirm.

### 10.2 Delete S3 State Bucket (if used)

```bash
# Empty bucket first
aws s3 rm s3://your-terraform-state-bucket --recursive

# Delete bucket
aws s3api delete-bucket --bucket your-terraform-state-bucket
```

### 10.3 Delete DynamoDB Table (if used)

```bash
aws dynamodb delete-table --table-name terraform-state-lock
```

### 10.4 Delete IAM Role

```bash
# Detach policies
aws iam detach-role-policy \
  --role-name GitHubActionsDeployRole \
  --policy-arn arn:aws:iam::aws:policy/AdministratorAccess

# Delete role
aws iam delete-role --role-name GitHubActionsDeployRole
```

## Next Steps

- Set up custom domain with Route53
- Add SSL/TLS certificate with ACM
- Configure auto-scaling policies
- Set up CloudWatch alarms
- Implement blue/green deployments
- Add bastion host for database access
- Set up VPN for private access

---

**Need Help?**
- Check GitHub Actions workflow logs
- Review CloudWatch logs
- Check AWS Console for resource status
- Verify IAM permissions
