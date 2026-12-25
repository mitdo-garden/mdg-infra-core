# What this service may do in AWS. The role already exists; this only adds permissions to it.
module "task_permissions" {
  source = "git::https://github.com/mitdo-garden/mdg-infra-terraform-modules.git//task-policy?ref=v0.8.0"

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
