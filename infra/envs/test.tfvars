vpc_name                  = "tero-test-vpc"
vpc_cidr_block            = "10.1.0.0/16"
public_subnet_cidr_blocks = ["10.1.1.0/24", "10.1.2.0/24"]
azs                       = ["us-east-1a", "us-east-1b"]
cluster_name              = "tero-test-eks"

kubernetes_version  = "1.35"
node_group_name     = "tero-test-nodes"
node_instance_types = ["t3.medium"]
node_desired_size   = 2
node_min_size       = 1
node_max_size       = 3
