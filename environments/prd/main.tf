# prd subnets inside the shared VPC (created by environments/dev).
module "subnets" {
  source = "git::https://github.com/mitdo-garden/mdg-infra-terraform-modules.git//vpc-subnets?ref=v0.4.0"

  providers = { aws = aws.prd }

  vpc_name        = "mdg"
  env             = "prd"
  public_netnums  = [2, 3]
  private_netnums = [12, 13]
}

module "ssm_parameters" {
  source = "git::https://github.com/mitdo-garden/mdg-infra-terraform-modules.git//ssm-parameters?ref=v0.4.0"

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
  }
}
