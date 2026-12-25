# Resources this service owns. Use modules from mdg-infra-terraform-modules.
module "orders_queue" {
  source = "git::https://github.com/mitdo-garden/mdg-infra-terraform-modules.git//sqs?ref=v0.8.0"

  name = "${var.name}-orders"
}

# Passed to the app as environment variables
output "env" {
  value = {
    ORDERS_QUEUE_URL = module.orders_queue.url
  }
}
