# Architecture Diagram

## High-Level Architecture

```
┌─────────────────────────────────────────────────────────────────────────┐
│                              AWS Cloud                                   │
│                                                                          │
│  ┌────────────────────────────────────────────────────────────────────┐ │
│  │                        VPC (10.0.0.0/16)                            │ │
│  │                                                                     │ │
│  │  ┌───────────────────────────────────────────────────────────────┐ │ │
│  │  │              Availability Zone A                              │ │ │
│  │  │                                                               │ │ │
│  │  │  ┌──────────────────┐  ┌──────────────────┐  ┌─────────────┐ │ │ │
│  │  │  │  Public Subnet   │  │ Private Subnet   │  │   DB Subnet │ │ │ │
│  │  │  │  10.0.1.0/24     │  │  10.0.11.0/24    │  │ 10.0.21.0/24│ │ │ │
│  │  │  │                  │  │                  │  │             │ │ │ │
│  │  │  │   ┌──────────┐   │  │  ┌───────────┐  │  │ ┌─────────┐ │ │ │ │
│  │  │  │   │   ALB    │   │  │  │ECS Task 1 │  │  │ │   RDS   │ │ │ │ │
│  │  │  │   │          │───┼──┼─▶│           │──┼──┼▶│ Primary │ │ │ │ │
│  │  │  │   └──────────┘   │  │  └───────────┘  │  │ └─────────┘ │ │ │ │
│  │  │  │                  │  │                  │  │             │ │ │ │
│  │  │  │   ┌──────────┐   │  │                  │  │             │ │ │ │
│  │  │  │   │ NAT GW 1 │   │  │                  │  │             │ │ │ │
│  │  │  │   └──────────┘   │  │                  │  │             │ │ │ │
│  │  │  └──────────────────┘  └──────────────────┘  └─────────────┘ │ │ │
│  │  └───────────────────────────────────────────────────────────────┘ │ │
│  │                                                                     │ │
│  │  ┌───────────────────────────────────────────────────────────────┐ │ │
│  │  │              Availability Zone B                              │ │ │
│  │  │                                                               │ │ │
│  │  │  ┌──────────────────┐  ┌──────────────────┐  ┌─────────────┐ │ │ │
│  │  │  │  Public Subnet   │  │ Private Subnet   │  │   DB Subnet │ │ │ │
│  │  │  │  10.0.2.0/24     │  │  10.0.12.0/24    │  │ 10.0.22.0/24│ │ │ │
│  │  │  │                  │  │                  │  │             │ │ │ │
│  │  │  │   ┌──────────┐   │  │  ┌───────────┐  │  │ ┌─────────┐ │ │ │ │
│  │  │  │   │   ALB    │   │  │  │ECS Task 2 │  │  │ │   RDS   │ │ │ │ │
│  │  │  │   │          │───┼──┼─▶│           │──┼──┼▶│Standby* │ │ │ │ │
│  │  │  │   └──────────┘   │  │  └───────────┘  │  │ └─────────┘ │ │ │ │
│  │  │  │                  │  │                  │  │             │ │ │ │
│  │  │  │   ┌──────────┐   │  │                  │  │   *Multi-AZ │ │ │ │
│  │  │  │   │ NAT GW 2 │   │  │                  │  │    enabled  │ │ │ │
│  │  │  │   └──────────┘   │  │                  │  │             │ │ │ │
│  │  │  └──────────────────┘  └──────────────────┘  └─────────────┘ │ │ │
│  │  └───────────────────────────────────────────────────────────────┘ │ │
│  │                                                                     │ │
│  │  ┌────────────────┐                                                │ │
│  │  │ Internet       │                                                │ │
│  │  │ Gateway        │                                                │ │
│  │  └────────────────┘                                                │ │
│  │          ▲                                                          │ │
│  └──────────┼──────────────────────────────────────────────────────────┘ │
│             │                                                            │
└─────────────┼────────────────────────────────────────────────────────────┘
              │
         ┌────┴────┐
         │ Internet│
         │  Users  │
         └─────────┘

┌─────────────────────────────────────────────────────────────────────────┐
│                          Supporting Services                             │
│                                                                          │
│  ┌────────────────┐  ┌────────────────┐  ┌────────────────┐            │
│  │      ECR        │  │ Secrets        │  │  CloudWatch    │            │
│  │  (Container     │  │ Manager        │  │    Logs        │            │
│  │   Registry)     │  │ (DB Creds)     │  │                │            │
│  └────────────────┘  └────────────────┘  └────────────────┘            │
│                                                                          │
└─────────────────────────────────────────────────────────────────────────┘
```

## Network Flow

### Incoming Request Flow
1. **User** → Internet
2. **Internet** → Internet Gateway
3. **Internet Gateway** → Application Load Balancer (Public Subnet)
4. **ALB** → ECS Task (Private Subnet)
5. **ECS Task** → RDS (Database Subnet)

### Outgoing Request Flow (e.g., pulling images)
1. **ECS Task** (Private Subnet) → NAT Gateway (Public Subnet)
2. **NAT Gateway** → Internet Gateway
3. **Internet Gateway** → Internet (ECR, etc.)

## Security Groups

```
┌─────────────────────────────────────────────────────────────────┐
│                       Security Group Rules                       │
├─────────────────────────────────────────────────────────────────┤
│                                                                  │
│  ALB Security Group:                                             │
│  ┌────────────────────────────────────────────────────────────┐ │
│  │ Inbound:  0.0.0.0/0 → Port 80 (HTTP)                       │ │
│  │           0.0.0.0/0 → Port 443 (HTTPS - if enabled)        │ │
│  │ Outbound: All traffic                                       │ │
│  └────────────────────────────────────────────────────────────┘ │
│                            │                                     │
│                            ▼                                     │
│  ECS Tasks Security Group:                                       │
│  ┌────────────────────────────────────────────────────────────┐ │
│  │ Inbound:  ALB SG → Port 80 (Container Port)                │ │
│  │ Outbound: All traffic                                       │ │
│  └────────────────────────────────────────────────────────────┘ │
│                            │                                     │
│                            ▼                                     │
│  RDS Security Group:                                             │
│  ┌────────────────────────────────────────────────────────────┐ │
│  │ Inbound:  ECS SG → Port 5432 (PostgreSQL)                  │ │
│  │ Outbound: All traffic                                       │ │
│  └────────────────────────────────────────────────────────────┘ │
│                                                                  │
└─────────────────────────────────────────────────────────────────┘
```

## CI/CD Pipeline Flow

```
┌────────────────────────────────────────────────────────────────────┐
│                      GitHub Actions Workflow                        │
├────────────────────────────────────────────────────────────────────┤
│                                                                     │
│  Stage 1: Infrastructure Deployment                                 │
│  ┌───────────────────────────────────────────────────────────────┐ │
│  │                                                               │ │
│  │  1. Developer pushes to main                                 │ │
│  │           │                                                   │ │
│  │           ▼                                                   │ │
│  │  2. GitHub Actions triggers                                  │ │
│  │           │                                                   │ │
│  │           ▼                                                   │ │
│  │  3. Authenticate via OIDC (no credentials stored!)           │ │
│  │           │                                                   │ │
│  │           ▼                                                   │ │
│  │  4. Terraform Init                                           │ │
│  │           │                                                   │ │
│  │           ▼                                                   │ │
│  │  5. Terraform Plan                                           │ │
│  │           │                                                   │ │
│  │           ▼                                                   │ │
│  │  6. Terraform Apply                                          │ │
│  │           │                                                   │ │
│  │           ▼                                                   │ │
│  │  7. Creates: VPC, ECR, ALB, ECS, RDS                         │ │
│  │                                                               │ │
│  └───────────────────────────────────────────────────────────────┘ │
│                                                                     │
│  Stage 2: Application Deployment                                    │
│  ┌───────────────────────────────────────────────────────────────┐ │
│  │                                                               │ │
│  │  1. Infrastructure ready                                     │ │
│  │           │                                                   │ │
│  │           ▼                                                   │ │
│  │  2. Build Docker image                                       │ │
│  │           │                                                   │ │
│  │           ▼                                                   │ │
│  │  3. Scan image with Trivy                                    │ │
│  │           │                                                   │ │
│  │           ▼                                                   │ │
│  │  4. Push to ECR                                              │ │
│  │           │                                                   │ │
│  │           ▼                                                   │ │
│  │  5. Update ECS Task Definition                               │ │
│  │           │                                                   │ │
│  │           ▼                                                   │ │
│  │  6. Deploy to ECS Service                                    │ │
│  │           │                                                   │ │
│  │           ▼                                                   │ │
│  │  7. Wait for service stability                               │ │
│  │           │                                                   │ │
│  │           ▼                                                   │ │
│  │  8. Deployment complete!                                     │ │
│  │                                                               │ │
│  └───────────────────────────────────────────────────────────────┘ │
│                                                                     │
└────────────────────────────────────────────────────────────────────┘
```

## Resource Dependencies

```
VPC
 ├── Subnets (Public, Private, Database)
 │    ├── Route Tables
 │    │    ├── Internet Gateway (Public)
 │    │    └── NAT Gateway (Private)
 │    │
 │    ├── ALB (Public Subnets)
 │    │    └── Target Group
 │    │         └── ECS Service
 │    │
 │    ├── ECS Cluster (Private Subnets)
 │    │    ├── ECS Service
 │    │    │    ├── Task Definition
 │    │    │    │    ├── Container Definition
 │    │    │    │    │    └── ECR Image
 │    │    │    │    └── IAM Roles
 │    │    │    │         ├── Task Execution Role
 │    │    │    │         └── Task Role
 │    │    │    └── Auto Scaling (optional)
 │    │    └── CloudWatch Logs
 │    │
 │    └── RDS (Database Subnets)
 │         ├── DB Subnet Group
 │         ├── Security Group
 │         └── Secrets Manager
 │              └── Database Credentials
 │
 ├── Security Groups
 │    ├── ALB Security Group
 │    ├── ECS Security Group
 │    └── RDS Security Group
 │
 └── ECR Repository
      └── Docker Images
```

## Data Flow - Application Request

```
1. User Request
   │
   ▼
2. DNS (ALB DNS Name)
   │
   ▼
3. Application Load Balancer
   │ ┌─ Health Check → ECS Tasks
   │ └─ Route Traffic → Healthy Tasks
   ▼
4. ECS Task (Fargate)
   │ ┌─ Retrieve Secrets → Secrets Manager (DB Creds)
   │ └─ Log Output → CloudWatch Logs
   ▼
5. Application Logic (Node.js)
   │ ┌─ Query Database
   │ └─ Process Request
   ▼
6. PostgreSQL RDS
   │ ┌─ Execute Query
   │ └─ Return Results
   ▼
7. Response to User
```

## Secrets Flow

```
┌────────────────────────────────────────────────────────────┐
│                    Secrets Management                       │
├────────────────────────────────────────────────────────────┤
│                                                             │
│  1. Terraform creates RDS                                   │
│     │                                                       │
│     ▼                                                       │
│  2. Random password generated                               │
│     │                                                       │
│     ▼                                                       │
│  3. Stored in Secrets Manager                               │
│     │                                                       │
│     ▼                                                       │
│  4. Secret ARN passed to ECS Task Definition                │
│     │                                                       │
│     ▼                                                       │
│  5. ECS Task starts                                         │
│     │                                                       │
│     ▼                                                       │
│  6. Task Execution Role retrieves secret                    │
│     │                                                       │
│     ▼                                                       │
│  7. Secrets injected as environment variables               │
│     │                                                       │
│     ▼                                                       │
│  8. Application uses DB credentials                         │
│                                                             │
│  Environment Variables in Container:                        │
│  ┌─────────────────────────────────────────────────────┐   │
│  │ DATABASE_URL = myapp-db.xxx.rds.amazonaws.com       │   │
│  │ DB_USERNAME  = dbadmin                              │   │
│  │ DB_PASSWORD  = <auto-generated-secure-password>     │   │
│  │ DB_NAME      = appdb                                │   │
│  │ DB_PORT      = 5432                                 │   │
│  └─────────────────────────────────────────────────────┘   │
│                                                             │
└────────────────────────────────────────────────────────────┘
```

## Cost Breakdown

```
┌─────────────────────────────────────────────────────────────┐
│              Monthly Cost Estimate (US East 1)              │
├─────────────────────────────────────────────────────────────┤
│                                                              │
│  ECS Fargate (1 task)                                        │
│  ├─ CPU: 0.25 vCPU × $0.04048/hr × 730 hrs = $7.39          │
│  └─ Memory: 0.5 GB × $0.004445/hr × 730 hrs = $1.62         │
│                                           Subtotal: $9.01    │
│                                                              │
│  RDS PostgreSQL (db.t3.micro)                                │
│  ├─ Instance: 730 hrs × $0.018/hr = $13.14                  │
│  └─ Storage: 20 GB × $0.115/GB = $2.30                      │
│                                           Subtotal: $15.44   │
│                                                              │
│  Application Load Balancer                                   │
│  ├─ Load Balancer Hours: 730 × $0.0225 = $16.43             │
│  └─ LCU Hours: ~$5/month (estimate)                         │
│                                           Subtotal: $21.43   │
│                                                              │
│  NAT Gateway (2x)                                            │
│  ├─ NAT Gateway Hours: 730 × 2 × $0.045 = $65.70            │
│  └─ Data Processing: ~$5/month (estimate)                   │
│                                           Subtotal: $70.70   │
│                                                              │
│  ECR                                                         │
│  └─ Storage: ~$1/month (small images)                       │
│                                           Subtotal: $1.00    │
│                                                              │
│  CloudWatch Logs                                             │
│  └─ Ingestion + Storage: ~$2/month                          │
│                                           Subtotal: $2.00    │
│                                                              │
│  Secrets Manager                                             │
│  └─ 1 secret × $0.40/month                                  │
│                                           Subtotal: $0.40    │
│                                                              │
│  ─────────────────────────────────────────────────────────  │
│  TOTAL MONTHLY COST:                           ~$120/month  │
│                                                              │
│  Cost Optimization Options:                                  │
│  • Use 1 NAT Gateway: -$35/month                            │
│  • Stop RDS when not in use: -$15/day                       │
│  • Use Spot instances: -40% ECS costs                       │
│  • RDS Reserved Instance: -30% RDS costs                    │
│                                                              │
└─────────────────────────────────────────────────────────────┘
```
