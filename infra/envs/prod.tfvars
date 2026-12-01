vpc_name                  = "tero-prod-vpc"
vpc_cidr_block            = "10.2.0.0/16"
public_subnet_cidr_blocks = ["10.2.1.0/24", "10.2.2.0/24"]
azs                       = ["us-east-1a", "us-east-1b"]
cluster_name              = "tero-prod-eks"

kubernetes_version  = "1.35"
node_group_name     = "tero-prod-nodes"
node_instance_types = ["t3.medium"]
node_desired_size   = 2
node_min_size       = 2
node_max_size       = 3
