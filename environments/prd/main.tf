# prd subnets inside the shared VPC (created by environments/dev).
module "subnets" {
  source = "git::https://github.com/mitdo-garden/mdg-infra-terraform-modules.git//vpc-subnets?ref=${var.modules_version}"

  providers = { aws = aws.prd }

  vpc_name        = "mdg"
  env             = "prd"
  public_netnums  = [2, 3]
  private_netnums = [12, 13, 14] # the third one is in zone c, for the TiDB endpoint
}

# Private connection to TiDB Cloud. dev shares it, as both use the same VPC.
module "endpoints" {
  source = "git::https://github.com/mitdo-garden/mdg-infra-terraform-modules.git//vpc-endpoints?ref=${var.modules_version}"

  providers = { aws = aws.prd }

  name            = "mdg-prd"
  vpc_id          = module.subnets.vpc_id
  subnet_ids      = [module.subnets.private_subnet_ids[2]] # the service is only in zone c
  interface_ports = [4000]                                 # TiDB

  endpoints = {
    tidb = {
      type         = "Interface"
      service_name = "com.amazonaws.vpce.eu-central-1.vpce-svc-02eb71b825ce1831f"
      region       = var.region
      private_dns  = true
    }
  }
}

module "ecs" {
  source = "git::https://github.com/mitdo-garden/mdg-infra-terraform-modules.git//ecs?ref=${var.modules_version}"

  providers = { aws = aws.prd }

  name                      = "mdg-prd-mitdo-cluster"
  default_capacity_provider = "FARGATE"
}

# Internal load balancer for the HTTP services: http://<service>.prd.mdg.internal
module "alb" {
  source = "git::https://github.com/mitdo-garden/mdg-infra-terraform-modules.git//alb?ref=${var.modules_version}"

  providers = { aws = aws.prd }

  name       = "mdg-prd"
  vpc_id     = module.subnets.vpc_id
  subnet_ids = module.subnets.private_subnet_ids
  domain     = "prd.mdg.internal"
}

module "ssm_parameters" {
  source = "git::https://github.com/mitdo-garden/mdg-infra-terraform-modules.git//ssm-parameters?ref=${var.modules_version}"

  providers = { aws = aws.prd }

  parameters = {
    "/mdg/common/prd/vpc/vpc_id" = { value = module.subnets.vpc_id }
    "/mdg/common/prd/vpc/cidr"   = { value = module.subnets.vpc_cidr }
    "/mdg/common/prd/vpc/public_subnet_ids" = {
      value = join(",", module.subnets.public_subnet_ids)
      type  = "StringList"
    }
    "/mdg/common/prd/vpc/private_subnet_ids" = {
      value = join(",", module.subnets.private_subnet_ids)
      type  = "StringList"
    }
    "/mdg/common/prd/ecs/cluster_name" = { value = module.ecs.cluster_name }
    "/mdg/common/prd/ecs/cluster_arn"  = { value = module.ecs.cluster_arn }

    "/mdg/common/prd/alb/listener_arn"      = { value = module.alb.listener_arn }
    "/mdg/common/prd/alb/security_group_id" = { value = module.alb.security_group_id }
    "/mdg/common/prd/alb/domain"            = { value = module.alb.domain }
  }
}
