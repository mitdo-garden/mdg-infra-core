# Every file in services/ becomes a service: a GitHub repo made from templates/service,
# an ECR repository (ecr.tf) and a build role. dev and prd add its task and deploy roles.
locals {
  services = {
    for s in [for f in fileset("${path.module}/../../services", "*.yaml") : yamldecode(file("${path.module}/../../services/${f}"))] :
    s.name => s
  }

  clusters = yamldecode(file("${path.module}/../../clusters.yaml"))
  # "unset" when missing or blank, which the check below rejects
  service_clusters = { for n, s in local.services : n => coalesce(try(s.cluster, null), "unset") }

  template = "${path.module}/../../templates/service"
  workflow = ".github/workflows/ci-cd.yml"
}

# Permissions are based on names, so "order" and "order-api" cannot both exist
resource "terraform_data" "service_names" {
  input = keys(local.services)

  lifecycle {
    precondition {
      condition     = alltrue([for n in keys(local.services) : can(regex("^[a-z][a-z0-9-]{1,38}[a-z0-9]$", n)) && !startswith(n, "mdg-") && n != "common"])
      error_message = "Service names must be 3-40 lowercase letters, digits or hyphens, and not \"common\" or start with \"mdg-\"."
    }
    precondition {
      condition     = alltrue([for c in values(local.service_clusters) : c != "unset" && contains(local.clusters, c)])
      error_message = "Every file in services/ must set \"cluster\" to a name from clusters.yaml (${join(", ", local.clusters)}). Missing or unknown in: ${join(", ", [for n, c in local.service_clusters : n if c == "unset" || !contains(local.clusters, c)])}."
    }
    # AWS trusts this workflow, so no wildcards, branches or other kinds of workflow
    precondition {
      condition     = alltrue([for s in values(local.services) : can(regex("^deploy-[a-z0-9-]+\\.ya?ml@v[0-9]+(\\.[0-9]+\\.[0-9]+)?$", s.workflow))])
      error_message = "Every file in services/ must set \"workflow\" to a deploy workflow of mdg-github-workflow-central and its tag, e.g. deploy-ecs-service.yml@v1. Missing or wrong in: ${join(", ", [for n, s in local.services : n if !can(regex("^deploy-[a-z0-9-]+\\.ya?ml@v[0-9]+(\\.[0-9]+\\.[0-9]+)?$", s.workflow))])}."
    }
    precondition {
      condition     = !anytrue(flatten([for a in keys(local.services) : [for b in keys(local.services) : startswith(b, "${a}-")]]))
      error_message = "A service name cannot be the start of another one, e.g. \"order\" and \"order-api\"."
    }
  }
}

module "service_repo" {
  source   = "git::https://github.com/mitdo-garden/mdg-infra-terraform-modules.git//github-repo?ref=${var.modules_version}"
  for_each = local.services

  name        = each.key
  description = try(each.value.description, "")

  # starter files: written once, then owned by the developers
  files = {
    for f in fileset(local.template, "**") : f => (
      f == "service.yaml"
      ? templatefile("${local.template}/${f}", { cluster = local.service_clusters[each.key] })
      : file("${local.template}/${f}")
    ) if f != local.workflow
  }

  central_workflow_repo = "mitdo-garden/mdg-github-workflow-central"

  depends_on = [terraform_data.service_names]
}

# Lets AWS check which repo and which workflow a deployment comes from
resource "github_actions_repository_oidc_subject_claim_customization_template" "service" {
  for_each = local.services

  repository         = module.service_repo[each.key].name
  use_default        = false
  include_claim_keys = ["repository", "job_workflow_ref"]
}

module "build_role" {
  source   = "git::https://github.com/mitdo-garden/mdg-infra-terraform-modules.git//service-build-role?ref=${var.modules_version}"
  for_each = local.services

  providers = { aws = aws.shared }

  service      = each.key
  workflow     = "mdg-github-workflow-central/.github/workflows/${replace(each.value.workflow, "@", "@refs/tags/")}"
  state_bucket = "mdg-org-terraform-infra-state-shared"
}

# Read-only SSH key so the service pipelines can download the private modules repo
resource "tls_private_key" "modules" {
  algorithm = "ED25519"
}

resource "github_repository_deploy_key" "modules" {
  repository = "mdg-infra-terraform-modules"
  title      = "service pipelines (read only)"
  key        = tls_private_key.modules.public_key_openssh
  read_only  = true
}

resource "github_actions_secret" "modules_ssh_key" {
  for_each = local.services

  repository  = module.service_repo[each.key].name
  secret_name = "MODULES_SSH_KEY"
  value       = tls_private_key.modules.private_key_openssh
}

# Added last, so the first pipeline run finds everything in place
resource "github_repository_file" "workflow" {
  for_each = local.services

  repository          = module.service_repo[each.key].name
  branch              = "main"
  file                = local.workflow
  content             = templatefile("${local.template}/${local.workflow}", { workflow = each.value.workflow })
  commit_message      = "Add ${local.workflow}"
  overwrite_on_create = true

  depends_on = [
    module.service_repo,
    module.build_role,
    github_actions_repository_oidc_subject_claim_customization_template.service,
    github_actions_secret.modules_ssh_key,
  ]
}
