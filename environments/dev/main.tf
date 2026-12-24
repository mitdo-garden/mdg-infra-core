# The one VPC used by dev and prd, plus the dev subnets.
# prd adds its own subnets to this VPC (environments/prd), so changes here can affect prd.
# v0.2.0 is the module version that builds a VPC together with an env's subnets.
module "vpc" {
  source = "git::https://github.com/mitdo-garden/mdg-infra-terraform-modules.git//vpc?ref=v0.2.0"

  providers = { aws = aws.dev }

  name = "mdg"
  envs = ["dev"]
  cidr = "10.10.0.0/16"
}

module "ssm_parameters" {
  source = "git::https://github.com/mitdo-garden/mdg-infra-terraform-modules.git//ssm-parameters?ref=v0.3.0"

  providers = { aws = aws.dev }

  parameters = {
    "/mdg/common/dev/vpc/vpc_id" = { value = module.vpc.vpc_id }
    "/mdg/common/dev/vpc/cidr"   = { value = module.vpc.vpc_cidr }
    "/mdg/common/dev/vpc/public_subnet_ids" = {
      value = join(",", module.vpc.public_subnet_ids["dev"])
      type  = "StringList"
    }
    "/mdg/common/dev/vpc/private_subnet_ids" = {
      value = join(",", module.vpc.private_subnet_ids["dev"])
      type  = "StringList"
    }
  }
}
