provider "aws" {
  region = var.aws_region
}

# Fetch Existing VPC
data "aws_vpc" "existing_vpc" {
  filter {
    name   = "tag:Name"
    values = [var.vpc_name_filter]
  }
}

# Fetch Private Subnets
data "aws_subnets" "private" {
  filter {
    name   = "vpc-id"
    values = [data.aws_vpc.existing_vpc.id]
  }
  filter {
    name   = "tag:Name"
    values = ["*private*"]
  }
}

# Fetch Public Subnets
data "aws_subnets" "public" {
  filter {
    name   = "vpc-id"
    values = [data.aws_vpc.existing_vpc.id]
  }
  filter {
    name   = "tag:Name"
    values = ["*public*"]
  }
}

# Fetch Private Route Tables
data "aws_route_tables" "private_tables" {
  vpc_id = data.aws_vpc.existing_vpc.id
  filter {
    name   = "tag:Name"
    values = ["*private*"]
  }
}

# NAT Gateway Module
module "nat_gateway" {
  source = "./modules/nat-gateway"

  create_nat_gateway      = var.create_nat_gateway
  name_prefix             = var.cluster_name
  public_subnet_id        = data.aws_subnets.public.ids[0]
  private_route_table_ids = data.aws_route_tables.private_tables.ids

  tags = merge(
    var.common_tags,
    {
      Component = "networking"
    }
  )
}

# EKS Cluster
module "eks" {
  source  = "terraform-aws-modules/eks/aws"
  version = "~> 21.0"

  name               = var.cluster_name
  kubernetes_version = var.kubernetes_version

  vpc_id     = data.aws_vpc.existing_vpc.id
  subnet_ids = data.aws_subnets.private.ids

  # Cluster Endpoint Access
  endpoint_public_access       = var.cluster_endpoint_public_access
  endpoint_private_access      = var.cluster_endpoint_private_access
  endpoint_public_access_cidrs = var.cluster_endpoint_public_access_cidrs

  # Authentication & Access
  enable_cluster_creator_admin_permissions = var.enable_cluster_creator_admin_permissions
  authentication_mode                      = var.authentication_mode

  # KMS Encryption
  create_kms_key                  = var.enable_kms_encryption
  kms_key_description             = "KMS key for EKS cluster ${var.cluster_name} encryption"
  kms_key_deletion_window_in_days = var.kms_deletion_window
  enable_kms_key_rotation         = true
  kms_key_aliases                 = var.enable_kms_encryption ? ["alias/${var.cluster_name}-eks"] : []

  # CloudWatch Logging
  enabled_log_types                      = var.cluster_enabled_log_types
  cloudwatch_log_group_retention_in_days = var.cloudwatch_log_group_retention_in_days

  # EKS Addons
  addons = {
    vpc-cni = {
      most_recent    = true
      before_compute = true  # Install CNI before node groups to avoid NetworkPluginNotReady
    }
    kube-proxy = {
      most_recent    = true
      before_compute = true  # Install before nodes for proper networking
    }
    coredns = {
      most_recent = true
      # coredns can be installed after nodes are ready
    }
  }

  # Managed Node Groups
  eks_managed_node_groups = {
    testnodegroup = {
      instance_types = var.node_instance_types
      min_size       = var.node_group_min_size
      max_size       = var.node_group_max_size
      desired_size   = var.node_group_desired_size

      labels = {
        role        = "testnodegroup"
        environment = var.environment
      }

      tags = merge(
        var.common_tags,
        {
          Name      = "${var.cluster_name}-node-group"
          NodeGroup = "testnodegroup"
        }
      )
    }
  }

  # Cluster Tags
  tags = merge(
    var.common_tags,
    {
      Environment    = var.environment
      ManagedBy      = "terraform"
      NatGatewayId   = var.create_nat_gateway ? module.nat_gateway.nat_gateway_id : "none"
    }
  )
}
