# AWS VPC Real-Time Project (Terraform)

This project builds a **production-grade AWS VPC architecture** using Terraform (opinionated, ready-to-run skeleton).

Region: `ap-south-1` (Mumbai) by default. Update provider region in `envs/prod/main.tf` if needed.

## Architecture
- VPC: 10.0.0.0/16
- 3 AZs with Public, Private (app) and Private (db) subnets
- IGW + NAT Gateways (one per AZ)
- Application Load Balancer in public subnets
- Auto Scaling Group for app servers in private subnets
- RDS (Multi-AZ) in DB subnets
- VPC Endpoints: S3 gateway
- VPC Flow Logs to CloudWatch

## How to use
1. Edit `envs/prod/variables.tf` and set values (DB password, key pair name if required).
2. `cd envs/prod`
3. `terraform init`
4. `terraform plan -out plan.tfplan`
5. `terraform apply plan.tfplan`

NOTE: This will create billable AWS resources. Destroy with `terraform destroy` when done.


--------------------------------------------------------------
Extra Informaion:
## Architecture
- **VPC**: 10.0.0.0/16, 3 AZs
- **Subnets**:
  - Public: 10.0.1.0/24, 10.0.2.0/24, 10.0.3.0/24
  - Private App: 10.0.11.0/24, 10.0.12.0/24, 10.0.13.0/24
  - Private DB: 10.0.21.0/24, 10.0.22.0/24, 10.0.23.0/24
- **IGW + NAT Gateways** for internet access
- **Application Load Balancer** in public subnets
- **Auto Scaling Group** for app servers in private subnets
- **RDS (Multi-AZ)** in DB subnets
- **Security Groups** (ALB, App, DB)
- **VPC Endpoints** (S3)
- **VPC Flow Logs** to CloudWatch

## Folder Structure
```
aws-vpc-project/
├─ modules/
│  ├─ vpc/        # vpc, subnets, route tables, igw
│  ├─ nat/        # nat gateways, eips
│  ├─ alb/        # alb, target groups, listeners
│  └─ rds/        # db subnet group + rds
├─ envs/
│  └─ prod/
│     ├─ main.tf
│     ├─ variables.tf
│     └─ outputs.tf
└─ README.md
```

## Usage
```bash
cd envs/prod
terraform init
terraform plan -out plan.tfplan
terraform apply plan.tfplan
# destroy when done
terraform destroy
```

## Notes
- Use **SSM Session Manager** instead of SSH for access.
- NAT Gateways cost money — use single NAT for dev, multi-NAT for prod.
- Attach **AmazonSSMManagedInstanceCore** to EC2 roles.
- Monitor via CloudWatch + VPC Flow Logs.

---------------------------------------------------------
Project summary

Goal: Build a highly available VPC for a 3-tier application:
	•	VPC: 10.0.0.0/16
	•	3 AZs (for HA)
	•	Public subnets (ALB, NATs, Bastion): 10.0.1.0/24, 10.0.2.0/24, 10.0.3.0/24
	•	Private app subnets (EC2 autoscaling group): 10.0.11.0/24, 10.0.12.0/24, 10.0.13.0/24
	•	Private DB subnets (RDS multi-AZ): 10.0.21.0/24, 10.0.22.0/24, 10.0.23.0/24
	•	Public Internet Access: Internet Gateway (IGW)
	•	Outbound internet for private instances: NAT Gateway (one per AZ for HA)
	•	S3 access from private instances: VPC Gateway Endpoint for S3
	•	Access management: SSM Session Manager + IAM role (avoid opening SSH broadly)
	•	Load balancer: Application Load Balancer (public)
	•	DB: RDS (multi-AZ) in private subnets
	•	Logging: VPC Flow Logs -> CloudWatch Logs
	•	Monitoring: CloudWatch alarms, ELB health checks

⸻

1) Design & planning (5–10 min)
	1.	Choose region: ap-south-1 (example).
	2.	Choose CIDR: 10.0.0.0/16. (Enough for many subnets.)
	3.	AZs: pick 3 AZs (ap-south-1a, 1b, 1c).
	4.	Security policy: no public SSH to private instances — use SSM/bastion.
	5.	Cost considerations: NAT Gateway per AZ costs — you can use a single NAT for dev but use one-per-AZ in prod.

⸻

2) Prerequisites
	•	AWS CLI configured with an IAM user that can create VPC resources or use a Cloud Admin role.
	•	Terraform (v1.4+ recommended) if using IaC.
	•	Key pair (for bastion if you want SSH, but prefer SSM).
	•	Basic knowledge of Terraform or willingness to run aws CLI commands.

⸻

3) Resource creation — step-by-step (Terraform examples + corresponding AWS CLI hints)

I recommend doing this via Terraform for repeatability. Below are key Terraform snippets and the AWS CLI equivalents when useful.

3.1 Create the VPC

Terraform (minimal):

3.6 Application Load Balancer + Target Group + Listener
	•	Create ALB in public subnets.
	•	Target group pointing to app instance port (8080).
	•	Listener on 80 (or 443 with certificate).
3.7 Launch Template / Auto Scaling Group (app layer)
	•	Create a launch template (AMI, instance type, user-data to install/run app).
	•	Create autoscaling group across private app subnets; attach to the ALB target group.

User-data (example installs NGINX serving a static page):
3.8 RDS (Postgres/MySQL) in private DB subnets
	•	Create db subnet group with DB subnets.
	•	Launch RDS with multi_az = true, publicly_accessible = false, security group = sg-db.

Terraform (abridged):
3.9 VPC Endpoints (S3 gateway, ECR/Docker interface endpoints optional)

S3 gateway endpoint (keeps S3 traffic inside the AWS network):
Interface endpoints (ECR, ECR.DKR, logs, secretsmanager) recommended for security.

3.10 VPC Flow Logs

Send flow logs to CloudWatch:

4) Access & Admin (best practice)
	•	Use SSM Session Manager instead of opening SSH. Attach AmazonSSMManagedInstanceCore policy to EC2 instance role.
	•	For admin access to ALB/RDS, use IAM + Secrets Manager for DB credentials.
	•	Use AWS Systems Manager Parameter Store or Secrets Manager to store DB password (do not hardcode).

To start session with SSM (AWS CLI):
5) Testing & validation (do these after deploy)
	1.	ALB DNS ping:
6) Hardening & production best practices
	•	Keep DB private and not publicly accessible.
	•	Use least privilege IAM roles for EC2 and services.
	•	Limit security group source CIDRs (avoid 0.0.0.0/0 for SSH/RDP).
	•	Use TLS on ALB (ACM certificate) and redirect HTTP->HTTPS.
	•	Enable encryption at rest (RDS, EBS) and in transit (TLS).
	•	Enable automatic minor version upgrades for RDS (consider maintenance windows).
	•	Use multi-AZ NATs and multi-AZ RDS for HA.
	•	Use CloudWatch alarms for CPU, disk, DB replica lag, ALB 5xx, etc.
	•	Enable GuardDuty, Config rules (VPC flow logs, S3 bucket policies), and AWS WAF for web protection if needed.

⸻

7) Cost considerations (high level)
	•	NAT Gateway: charged per hour per NAT + per GB data processed — one of the largest VPC costs.
	•	ALB: per-hour + LCU (load) cost.
	•	RDS multi-AZ: about 2x single AZ cost.
	•	EIPs cost if not attached.
For dev, use a single NAT for cost saving and smaller instance classes.

⸻

8) Useful AWS CLI & terraform commands

Terraform:
terraform init
terraform plan -out plan.tfplan
terraform apply plan.tfplan
# destroy when done
terraform destroy


AWS CLI for quick resource checks:

aws ec2 describe-vpcs --filters "Name=tag:Name,Values=prod-vpc"
aws ec2 describe-subnets --filters "Name=vpc-id,Values=<vpc-id>"
aws elbv2 describe-load-balancers
aws rds describe-db-instances

9) Troubleshooting checklist (common issues)
	•	No internet from private instance:
	•	Check private route table points to NAT gateway and NAT is in a public subnet (with IGW route).
	•	Check NAT EIP allocation and NAT status (failed EIP => NAT unusable).
	•	ALB returning 502/503:
	•	Check target group health checks; ensure security group allows ALB->target port.
	•	Ensure app is listening on the port and user-data configured properly.
	•	DB connection refused:
	•	Verify RDS SG allows inbound from app SG.
	•	DB subnet group includes private DB subnets and “publicly_accessible” is false.
	•	VPC peering DNS hostnames not resolving:
	•	Enable enableDnsHostnames and enableDnsSupport and set allowDnsResolutionFromRemoteVpc when needed.

⸻

10) Optional extensions (next steps)
	•	Add IAM policies + CodePipeline/CodeDeploy for CI/CD deployment to autoscaling group.
	•	Use AWS Load Balancer Controller + EKS (Kubernetes) to run app on EKS in private subnets.
	•	Add Route 53 private hosted zone and use internal DNS for microservices.
	•	Implement Transit Gateway for multi-VPC architecture.

⸻

Deliverables (what you’ll end up with)
	•	Terraform code to create VPC, subnets, IGW, NATs, route tables, ALB, ASG, RDS, VPC endpoints, Flow logs, Security Groups.
	•	Working 3-tier HA environment reachable at ALB DNS.
	•	SSM-managed instances (no open SSH).
	•	Monitoring (CloudWatch metrics + flow logs).

⸻

Short Terraform project layout suggestion
vpc-project/
├─ modules/
│  ├─ vpc/        # vpc, subnets, route tables, igw
│  ├─ nat/        # nat gws, eips
│  ├─ alb/        # alb, target groups, listeners
│  └─ rds/        # db subnet group + rds
├─ envs/
│  └─ prod/
│     ├─ main.tf
│     ├─ variables.tf
│     └─ outputs.tf
└─ README.md

-----------------------------------------------------------