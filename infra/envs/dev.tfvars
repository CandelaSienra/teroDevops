vpc_name                  = "tero-dev-vpc"
vpc_cidr_block            = "10.0.0.0/16"
public_subnet_cidr_blocks = ["10.0.1.0/24", "10.0.2.0/24"]
azs                       = ["us-east-1a", "us-east-1b"]
cluster_name              = "tero-dev-eks"
