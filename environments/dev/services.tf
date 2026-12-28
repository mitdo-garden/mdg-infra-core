# Task roles for the services listed in services/. Each service adds its own permissions.
locals {
  services = {
    for s in [for f in fileset("${path.module}/../../services", "*.yaml") : yamldecode(file("${path.module}/../../services/${f}"))] :
    s.name => s
  }
}

# dev services can never reach beyond this, whatever permissions they add
module "task_boundary" {
  source = "git::https://github.com/mitdo-garden/mdg-infra-terraform-modules.git//task-boundary?ref=${var.modules_version}"

  providers = { aws = aws.dev }

  env = "dev"
}

module "task_role" {
  source   = "git::https://github.com/mitdo-garden/mdg-infra-terraform-modules.git//task-role?ref=${var.modules_version}"
  for_each = local.services

  providers = { aws = aws.dev }

  name                 = "mdg-dev-${each.key}-task"
  permissions_boundary = module.task_boundary.arn
}

# What the pipeline of each service uses to deploy to dev
module "deploy_role" {
  source   = "git::https://github.com/mitdo-garden/mdg-infra-terraform-modules.git//service-deploy-role?ref=${var.modules_version}"
  for_each = local.services

  providers = { aws = aws.dev }

  service  = each.key
  env      = "dev"
  workflow = "mdg-github-workflow-central/.github/workflows/${replace(each.value.workflow, "@", "@refs/tags/")}"
}
