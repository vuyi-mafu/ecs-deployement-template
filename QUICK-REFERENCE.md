# Quick Reference Guide

## 🚀 Quick Commands

### Deploy Everything
```bash
git add .
git commit -m "Deploy infrastructure and application"
git push origin main
```

### Get Application URL
```bash
cd terraform/environments/dev
terraform output alb_url
```

### View Logs
```bash
aws logs tail /ecs/myapp --follow
```

### Get Database Credentials
```bash
aws secretsmanager get-secret-value \
  --secret-id $(cd terraform/environments/dev && terraform output -raw db_secret_name) \
  --query SecretString --output text | jq .
```

## 📊 Architecture Overview

```
Internet
    │
    ├─→ ALB (Public Subnets)
    │       │
    │       ├─→ ECS Fargate Tasks (Private Subnets)
    │       │       │
    │       │       └─→ RDS PostgreSQL (Database Subnets)
    │       │
    │       └─→ ECR (Container Registry)
    │
    └─→ NAT Gateway → ECS Tasks (for internet access)
```

## 🗂️ Key Files

| File | Purpose |
|------|---------|
| `terraform/environments/dev/main.tf` | Main infrastructure configuration |
| `terraform/environments/dev/variables.tf` | Configuration variables |
| `.github/workflows/deploy-infrastructure.yml` | Infrastructure deployment workflow |
| `.github/workflows/build-deploy-app.yml` | Application deployment workflow |
| `app/Dockerfile` | Container definition |
| `app/index.js` | Application code |

## 🔑 GitHub Secrets Required

| Secret | Example Value |
|--------|---------------|
| `AWS_ROLE_TO_ASSUME` | `arn:aws:iam::123456789012:role/GitHubActionsDeployRole` |

## 🌐 Important Outputs

After deployment, these outputs are available:

```bash
cd terraform/environments/dev
terraform output
```

- `alb_url` - Application URL
- `ecr_repository_url` - Docker image repository
- `ecs_cluster_name` - ECS cluster name
- `ecs_service_name` - ECS service name
- `db_endpoint` - Database endpoint
- `db_secret_arn` - Database credentials secret ARN

## 📦 Default Resources Created

### Networking
- 1 VPC (10.0.0.0/16)
- 2 Public Subnets (for ALB)
- 2 Private Subnets (for ECS)
- 2 Database Subnets (for RDS)
- 2 NAT Gateways
- 1 Internet Gateway

### Compute
- 1 ECS Cluster
- 1 ECS Service (Fargate)
- 1-N ECS Tasks (based on desired count)

### Storage
- 1 ECR Repository
- 1 RDS PostgreSQL Instance (db.t3.micro)

### Networking
- 1 Application Load Balancer
- 1 Target Group
- Security Groups (ALB, ECS, RDS)

### Secrets & Monitoring
- 1 Secrets Manager Secret (DB credentials)
- CloudWatch Log Groups
- IAM Roles (Task Execution, Task Role)

## 💰 Estimated Monthly Costs (US East 1)

**Development Configuration:**
- ECS Fargate (1 task, 0.25 vCPU, 0.5 GB): ~$7/month
- RDS db.t3.micro (Single-AZ): ~$15/month
- NAT Gateway (2x): ~$64/month
- ALB: ~$22/month
- **Total: ~$108/month**

**Cost Savings Tips:**
- Use single NAT Gateway: -$32/month
- Use spot instances for dev/test
- Stop RDS when not in use
- Use RDS Reserved Instances for production

## 🔧 Common Modifications

### Change Task Resources
Edit `terraform/environments/dev/variables.tf`:
```hcl
variable "task_cpu" {
  default = 512  # 0.5 vCPU
}
variable "task_memory" {
  default = 1024  # 1 GB
}
```

### Enable Auto Scaling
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

### Change RDS Instance
```hcl
variable "rds_instance_class" {
  default = "db.t3.small"  # More powerful
}
```

### Enable Multi-AZ RDS
```hcl
variable "rds_multi_az" {
  default = true
}
```

## 🐛 Troubleshooting Checklist

### Application Not Accessible
- [ ] Check ALB DNS name is correct
- [ ] Verify target health: `aws elbv2 describe-target-health --target-group-arn <ARN>`
- [ ] Check ECS service running count matches desired
- [ ] Review CloudWatch logs for errors
- [ ] Verify security group rules

### Database Connection Issues
- [ ] Check secrets are correctly configured
- [ ] Verify ECS security group can reach RDS
- [ ] Confirm RDS is in correct subnets
- [ ] Check RDS security group allows inbound from ECS

### Terraform Errors
- [ ] Verify AWS credentials/role
- [ ] Check for resource name conflicts
- [ ] Validate terraform syntax: `terraform validate`
- [ ] Review state file for corruption

### GitHub Actions Failures
- [ ] Check `AWS_ROLE_TO_ASSUME` secret is set
- [ ] Verify IAM role trust policy
- [ ] Review workflow logs for specific errors
- [ ] Ensure repository name matches trust policy

## 📝 Useful AWS CLI Commands

### ECS Service Status
```bash
aws ecs describe-services \
  --cluster myapp-cluster \
  --services myapp-service
```

### ECS Task Details
```bash
aws ecs list-tasks --cluster myapp-cluster
aws ecs describe-tasks --cluster myapp-cluster --tasks <task-id>
```

### View Task Logs
```bash
aws logs tail /ecs/myapp --follow
```

### ECR Images
```bash
aws ecr list-images --repository-name myapp
```

### RDS Status
```bash
aws rds describe-db-instances --db-instance-identifier myapp-db
```

### Target Group Health
```bash
aws elbv2 describe-target-health \
  --target-group-arn <your-tg-arn>
```

## 🔄 Update Workflows

### Update Application Only
```bash
# Make changes to app/
git add app/
git commit -m "Update application"
git push origin main
```
Triggers: `build-deploy-app.yml`

### Update Infrastructure Only
```bash
# Make changes to terraform/
git add terraform/
git commit -m "Update infrastructure"
git push origin main
```
Triggers: `deploy-infrastructure.yml`

## 🎯 Best Practices

### Development
- Use `db.t3.micro` for cost savings
- Set `rds_skip_final_snapshot = true`
- Use single NAT Gateway
- Disable deletion protection

### Production
- Use larger instance types
- Enable Multi-AZ for RDS
- Set `rds_skip_final_snapshot = false`
- Enable deletion protection
- Use separate AWS accounts/environments
- Implement proper backup strategies
- Set up monitoring and alerting
- Use private ECR endpoint
- Enable Container Insights

## 📞 Support Resources

- [AWS ECS Documentation](https://docs.aws.amazon.com/ecs/)
- [Terraform AWS Provider](https://registry.terraform.io/providers/hashicorp/aws/latest/docs)
- [GitHub Actions OIDC](https://docs.github.com/en/actions/deployment/security-hardening-your-deployments/configuring-openid-connect-in-amazon-web-services)
- CloudWatch Logs: `/ecs/myapp`
- GitHub Actions: Repository → Actions tab

## ⚡ Performance Tips

- Use CloudFront with ALB for global distribution
- Implement caching strategy
- Enable ECS Service Auto Scaling
- Use RDS read replicas for read-heavy workloads
- Enable ALB access logs for analysis
- Implement health checks properly
- Use AWS X-Ray for distributed tracing

---

Last Updated: February 2026
