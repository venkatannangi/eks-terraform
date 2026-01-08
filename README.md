# EKS Terraform Infrastructure

Production-ready AWS EKS cluster infrastructure with modular architecture, automated deployment, and best practices.

## Features

- **Modular Architecture**: Separated NAT Gateway module for reusability
- **Security**: KMS encryption for cluster secrets, CloudWatch logging enabled
- **Automation**: Makefile for common operations and fresh cluster deployment
- **Flexibility**: Fully configurable via variables
- **Best Practices**: Input validation, proper tagging, version constraints

## Architecture

```
┌─────────────────────────────────────────────┐
│              VPC (Existing)                 │
│                                             │
│  ┌──────────────┐      ┌──────────────┐   │
│  │   Public     │      │   Private    │   │
│  │   Subnet     │      │   Subnet     │   │
│  │              │      │              │   │
│  │  NAT GW  <───┼──────┼─── EKS      │   │
│  │  + EIP       │      │   Nodes      │   │
│  └──────────────┘      └──────────────┘   │
│                                             │
└─────────────────────────────────────────────┘
         │
         ▼
    Internet Gateway
```

## Prerequisites

- **Terraform**: >= 1.3.0
- **AWS CLI**: >= 2.x configured with appropriate credentials
- **kubectl**: For cluster management (optional but recommended)
- **Existing VPC**: With public and private subnets (tagged appropriately)

### Required AWS Permissions

Your IAM user/role needs permissions for:
- EC2 (VPC, Subnets, NAT Gateway, EIP, Security Groups)
- EKS (Cluster, Node Groups)
- IAM (Roles, Policies)
- KMS (Key creation and management)
- CloudWatch (Log Groups)

## Quick Start

### 1. Clone and Configure

```bash
cd eks-terraform

# Copy example variables
cp terraform.tfvars.example terraform.tfvars

# Edit with your configuration
vim terraform.tfvars
```

### 2. Deploy Infrastructure

Using Makefile (Recommended):
```bash
# Run pre-flight checks
make pre-flight

# Initialize and plan
make plan

# Apply changes
make apply

# Configure kubectl
make kubeconfig
```

Using Terraform directly:
```bash
terraform init
terraform plan
terraform apply
aws eks update-kubeconfig --region eu-west-1 --name my-simple-eks-cluster
```

### 3. Verify Deployment

```bash
# Test cluster connectivity
make test

# Or manually
kubectl get nodes
kubectl get pods --all-namespaces
```

## Makefile Commands

| Command | Description |
|---------|-------------|
| `make help` | Show all available commands |
| `make pre-flight` | Run pre-flight checks (AWS credentials, tools) |
| `make init` | Initialize Terraform with pre-flight checks |
| `make validate` | Validate Terraform configuration |
| `make fmt` | Format all Terraform files |
| `make plan` | Create execution plan |
| `make apply` | Apply changes (with confirmation) |
| `make apply-auto` | Apply changes without confirmation |
| `make destroy` | Destroy all infrastructure (with confirmation) |
| `make kubeconfig` | Configure kubectl for the cluster |
| `make test` | Test cluster connectivity |
| `make fresh-cluster` | **Complete fresh cluster setup** |
| `make clean` | Clean Terraform cache (preserves state) |
| `make clean-all` | Clean everything including state files |
| `make output` | Show all Terraform outputs |
| `make state` | Show Terraform state list |
| `make upgrade` | Upgrade providers and modules |

## Fresh Cluster Deployment

To create a completely fresh cluster without any issues from previous deployments:

```bash
make fresh-cluster
```

This command will:
1. Destroy existing infrastructure
2. Clean up all Terraform state and cache
3. Reinitialize Terraform
4. Deploy fresh infrastructure
5. Test cluster connectivity

**Note**: This is a destructive operation. Type `fresh` when prompted to confirm.

## Configuration

### Required Variables

Edit `terraform.tfvars`:

```hcl
aws_region   = "eu-west-1"
cluster_name = "my-eks-cluster"
environment  = "production"
```

### Common Variables

```hcl
# Cluster Configuration
kubernetes_version = "1.31"
vpc_name_filter    = "main-vpc"

# Node Group
node_instance_types     = ["t3.medium"]
node_group_min_size     = 1
node_group_max_size     = 5
node_group_desired_size = 3

# Networking
create_nat_gateway = true

# Security
enable_kms_encryption = true
cluster_endpoint_public_access_cidrs = ["1.2.3.4/32"]  # Restrict to your IP

# Logging
cluster_enabled_log_types = ["api", "audit", "authenticator"]
cloudwatch_log_group_retention_in_days = 7
```

### Full Variables Reference

| Variable | Type | Default | Description |
|----------|------|---------|-------------|
| `aws_region` | string | `"eu-west-1"` | AWS region |
| `cluster_name` | string | `"my-simple-eks-cluster"` | EKS cluster name |
| `kubernetes_version` | string | `"1.31"` | Kubernetes version |
| `environment` | string | `"development"` | Environment name |
| `vpc_name_filter` | string | `"main-vpc"` | VPC name tag filter |
| `create_nat_gateway` | bool | `true` | Create NAT Gateway |
| `cluster_endpoint_public_access` | bool | `true` | Enable public endpoint |
| `cluster_endpoint_private_access` | bool | `true` | Enable private endpoint |
| `cluster_endpoint_public_access_cidrs` | list(string) | `["0.0.0.0/0"]` | Public access CIDRs |
| `node_instance_types` | list(string) | `["t3.medium"]` | Node instance types |
| `node_group_min_size` | number | `1` | Minimum nodes |
| `node_group_max_size` | number | `3` | Maximum nodes |
| `node_group_desired_size` | number | `2` | Desired nodes |
| `enable_kms_encryption` | bool | `true` | Enable KMS encryption |
| `kms_deletion_window` | number | `10` | KMS key deletion window (days) |
| `cluster_enabled_log_types` | list(string) | `["api", "audit", ...]` | Control plane log types |
| `cloudwatch_log_group_retention_in_days` | number | `7` | Log retention days |
| `common_tags` | map(string) | `{}` | Common resource tags |

## Outputs

After deployment, get outputs:

```bash
make output

# Or
terraform output
```

Available outputs:
- `cluster_endpoint` - EKS API endpoint
- `cluster_id` - Cluster name
- `cluster_certificate_authority_data` - CA certificate (sensitive)
- `nat_gateway_public_ip` - NAT Gateway public IP
- `configure_kubectl` - kubectl config command
- And more...

## Module Structure

```
eks-terraform/
├── main.tf                 # Root module - orchestrates resources
├── variables.tf            # Input variable definitions
├── outputs.tf              # Output value definitions
├── versions.tf             # Provider version constraints
├── Makefile                # Automation commands
├── README.md               # This file
├── terraform.tfvars        # Your configuration (not in git)
├── terraform.tfvars.example # Example configuration
├── .gitignore              # Git ignore rules
└── modules/
    └── nat-gateway/        # NAT Gateway module
        ├── main.tf
        ├── variables.tf
        ├── outputs.tf
        └── README.md
```

## Security Best Practices

### 1. Restrict Public Access

```hcl
cluster_endpoint_public_access_cidrs = ["YOUR_IP/32"]
```

### 2. Enable KMS Encryption

```hcl
enable_kms_encryption = true
```

### 3. Enable Control Plane Logging

```hcl
cluster_enabled_log_types = ["api", "audit", "authenticator", "controllerManager", "scheduler"]
```

### 4. Protect State Files

```bash
# Never commit state files
echo "*.tfstate*" >> .gitignore
```

### 5. Use IAM Roles for Service Accounts (IRSA)

After cluster creation, configure IRSA for pod-level permissions.

## Troubleshooting

### Issue: "Error: Unauthorized"

**Solution**: Update kubeconfig
```bash
make kubeconfig
```

### Issue: "Node group creation failed"

**Solution**: Check NAT Gateway and route tables
```bash
terraform output nat_gateway_id
aws ec2 describe-nat-gateways --nat-gateway-ids <id>
```

### Issue: "VPC not found"

**Solution**: Verify VPC name tag
```bash
aws ec2 describe-vpcs --filters "Name=tag:Name,Values=main-vpc"
```

### Issue: Invalid Kubernetes version

**Solution**: Use supported versions (1.28+)
```hcl
kubernetes_version = "1.31"
```

### Issue: State file conflicts

**Solution**: For fresh start
```bash
make fresh-cluster
```

## Upgrading

### Upgrade Kubernetes Version

1. Update `kubernetes_version` in `terraform.tfvars`
2. Apply changes:
```bash
make plan
make apply
```

### Upgrade Terraform Providers

```bash
make upgrade
```

## Cleanup

### Destroy Infrastructure

```bash
# With confirmation
make destroy

# Without confirmation (DANGEROUS)
make destroy-auto
```

### Clean Local Files

```bash
# Clean cache (preserves state)
make clean

# Clean everything (DANGEROUS)
make clean-all
```

## Cost Optimization

- **NAT Gateway**: ~$32/month + data transfer (~$0.045/GB)
- **EKS Control Plane**: ~$73/month
- **EC2 Nodes**: t3.medium ~$30/month per node
- **EBS Volumes**: ~$0.10/GB-month

**Estimated Monthly Cost** (2x t3.medium): ~$165-200/month

### Cost-Saving Tips

1. Use Spot Instances for non-prod:
```hcl
capacity_type = "SPOT"
```

2. Disable NAT Gateway for dev:
```hcl
create_nat_gateway = false
```

3. Use smaller instances:
```hcl
node_instance_types = ["t3.small"]
```

4. Reduce log retention:
```hcl
cloudwatch_log_group_retention_in_days = 1
```

## Contributing

1. Format code: `make fmt`
2. Validate: `make validate`
3. Test changes thoroughly
4. Update documentation

## Support

- **Issues**: Create an issue in your repository
- **AWS Documentation**: https://docs.aws.amazon.com/eks/
- **Terraform Registry**: https://registry.terraform.io/modules/terraform-aws-modules/eks/aws

## License

This project is licensed under the MIT License.

## Acknowledgments

- Uses [terraform-aws-modules/eks/aws](https://github.com/terraform-aws-modules/terraform-aws-eks) module
- Follows AWS EKS best practices
