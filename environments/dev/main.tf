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

# Private connection to the dev TiDB Cloud cluster
module "endpoints" {
  source = "git::https://github.com/mitdo-garden/mdg-infra-terraform-modules.git//vpc-endpoints?ref=${var.modules_version}"

  providers = { aws = aws.dev }

  name            = "mdg-dev"
  vpc_id          = module.subnets.vpc_id
  subnet_ids      = module.subnets.private_subnet_ids
  interface_ports = [4000] # TiDB

  endpoints = {
    tidb = {
      type         = "Interface"
      service_name = "com.amazonaws.vpce.eu-central-1.vpce-svc-02eb71b825ce1831f"
      region       = var.region
      private_dns  = true
    }
  }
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
  }
}
