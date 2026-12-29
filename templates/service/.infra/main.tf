# Resources this service owns. Use modules from mdg-infra-terraform-modules.

# Tag of mdg-infra-terraform-modules used by every module here. Change it here to upgrade.
variable "modules_version" {
  type    = string
  default = "v0.18.0"
  const   = true # allows use in module sources
}

module "orders_queue" {
  source = "git::https://github.com/mitdo-garden/mdg-infra-terraform-modules.git//sqs?ref=${var.modules_version}"

  name = "${var.name}-orders"
}

# What this service may do in AWS. The role already exists; this only adds permissions to it.
module "task_permissions" {
  source = "git::https://github.com/mitdo-garden/mdg-infra-terraform-modules.git//task-policy?ref=${var.modules_version}"

  role = "${var.name}-task"

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect   = "Allow"
      Action   = ["sqs:SendMessage"]
      Resource = [module.orders_queue.arn]
    }]
  })
}

# Passed to the app as environment variables
output "env" {
  value = {
    ORDERS_QUEUE_URL = module.orders_queue.url
  }
}
