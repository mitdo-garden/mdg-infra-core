# The one VPC used by dev and prd, plus the dev subnets.
# prd adds its own subnets to this VPC (environments/prd), so changes here can affect prd.
module "vpc" {
  source = "git::https://github.com/mitdo-garden/mdg-infra-terraform-modules.git//vpc?ref=${var.modules_version}"

  providers = { aws = aws.dev }

  name = "mdg"
  cidr = "10.10.0.0/16"
}

module "subnets" {
  source = "git::https://github.com/mitdo-garden/mdg-infra-terraform-modules.git//vpc-subnets?ref=${var.modules_version}"

  providers  = { aws = aws.dev }
  depends_on = [module.vpc] # the VPC must exist before it can be looked up

  vpc_name        = "mdg"
  env             = "dev"
  public_netnums  = [0, 1]
  private_netnums = [10, 11]
}

module "ecs" {
  source = "git::https://github.com/mitdo-garden/mdg-infra-terraform-modules.git//ecs?ref=${var.modules_version}"

  providers = { aws = aws.dev }

  name                      = "mdg-dev-mitdo-cluster"
  default_capacity_provider = "FARGATE_SPOT" # cheaper, but tasks can be interrupted
}

# Internal load balancer for the HTTP services: http://<service>.dev.mdg.internal
module "alb" {
  source = "git::https://github.com/mitdo-garden/mdg-infra-terraform-modules.git//alb?ref=${var.modules_version}"

  providers = { aws = aws.dev }

  name       = "mdg-dev"
  vpc_id     = module.subnets.vpc_id
  subnet_ids = module.subnets.private_subnet_ids
  domain     = "dev.mdg.internal"
}

module "ssm_parameters" {
  source = "git::https://github.com/mitdo-garden/mdg-infra-terraform-modules.git//ssm-parameters?ref=${var.modules_version}"

  providers = { aws = aws.dev }

  parameters = {
    "/mdg/common/dev/vpc/vpc_id" = { value = module.subnets.vpc_id }
    "/mdg/common/dev/vpc/cidr"   = { value = module.subnets.vpc_cidr }
    "/mdg/common/dev/vpc/public_subnet_ids" = {
      value = join(",", module.subnets.public_subnet_ids)
      type  = "StringList"
    }
    "/mdg/common/dev/vpc/private_subnet_ids" = {
      value = join(",", module.subnets.private_subnet_ids)
      type  = "StringList"
    }
    "/mdg/common/dev/ecs/cluster_name" = { value = module.ecs.cluster_name }
    "/mdg/common/dev/ecs/cluster_arn"  = { value = module.ecs.cluster_arn }

    "/mdg/common/dev/alb/listener_arn"      = { value = module.alb.listener_arn }
    "/mdg/common/dev/alb/security_group_id" = { value = module.alb.security_group_id }
    "/mdg/common/dev/alb/domain"            = { value = module.alb.domain }
  }
}
