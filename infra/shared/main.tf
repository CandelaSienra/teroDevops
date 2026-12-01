module "ecr" {
  source           = "../modules/ecr"
  repository_names = var.repository_names
}

