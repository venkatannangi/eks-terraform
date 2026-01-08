# NAT Gateway Module

This module creates an AWS NAT Gateway with Elastic IP and configures route tables for private subnet internet access.

## Features

- Creates Elastic IP for NAT Gateway
- Provisions NAT Gateway in specified public subnet
- Configures routes in private route tables
- Conditional creation support
- Customizable tagging

## Usage

```hcl
module "nat_gateway" {
  source = "./modules/nat-gateway"

  name_prefix              = "my-eks"
  public_subnet_id         = "subnet-12345678"
  private_route_table_ids  = ["rtb-12345678", "rtb-87654321"]
  create_nat_gateway       = true

  tags = {
    Environment = "production"
    ManagedBy   = "terraform"
  }
}
```

## Inputs

| Name | Description | Type | Default | Required |
|------|-------------|------|---------|----------|
| create_nat_gateway | Whether to create NAT Gateway | `bool` | `true` | no |
| name_prefix | Prefix for resource names | `string` | `"eks"` | no |
| public_subnet_id | ID of the public subnet where NAT Gateway will be created | `string` | n/a | yes |
| private_route_table_ids | List of private route table IDs to add NAT Gateway route | `list(string)` | `[]` | no |
| tags | Additional tags for NAT Gateway resources | `map(string)` | `{}` | no |

## Outputs

| Name | Description |
|------|-------------|
| nat_gateway_id | ID of the NAT Gateway |
| nat_gateway_public_ip | Public IP address of the NAT Gateway |
| elastic_ip_id | ID of the Elastic IP |
| nat_gateway_network_interface_id | Network interface ID of the NAT Gateway |

## Notes

- The NAT Gateway is created in the first public subnet provided
- All specified private route tables will be updated with a default route to the NAT Gateway
- EIP and NAT Gateway creation is conditional based on `create_nat_gateway` variable
