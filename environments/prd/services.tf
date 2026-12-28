# Task roles for the services listed in services/. Each service adds its own permissions.
locals {
  services = {
    for s in [for f in fileset("${path.module}/../../services", "*.yaml") : yamldecode(file("${path.module}/../../services/${f}"))] :
    s.name => s
  }
}

# prd services can never reach beyond this, whatever permissions they add
module "task_boundary" {
  source = "git::https://github.com/mitdo-garden/mdg-infra-terraform-modules.git//task-boundary?ref=${var.modules_version}"

  providers = { aws = aws.prd }

  env = "prd"
}

module "task_role" {
  source   = "git::https://github.com/mitdo-garden/mdg-infra-terraform-modules.git//task-role?ref=${var.modules_version}"
  for_each = local.services

  providers = { aws = aws.prd }

  name                 = "mdg-prd-${each.key}-task"
  permissions_boundary = module.task_boundary.arn
}

# What the pipeline of each service uses to deploy to prd
module "deploy_role" {
  source   = "git::https://github.com/mitdo-garden/mdg-infra-terraform-modules.git//service-deploy-role?ref=${var.modules_version}"
  for_each = local.services

  providers = { aws = aws.prd }

  service  = each.key
  env      = "prd"
  workflow = "mdg-github-workflow-central/.github/workflows/${replace(each.value.workflow, "@", "@refs/tags/")}"
}
