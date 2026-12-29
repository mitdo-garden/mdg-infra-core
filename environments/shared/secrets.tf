# Lets the pipeline of each service create and read its own secrets, kept here in the shared account.
# It creates them without a value and can never change or delete one.
# One role per service and env, so dev can never read the secrets of prd.
locals {
  secret_readers = {
    for pair in setproduct(keys(var.workload_account_ids), keys(local.services)) :
    "mdg-${pair[0]}-${pair[1]}" => { env = pair[0], service = pair[1] }
  }
}

resource "aws_iam_role" "secrets_read" {
  for_each = local.secret_readers
  provider = aws.shared

  name = "${each.key}-secrets-read"

  # Only the deploy role of the same service and env
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Action    = "sts:AssumeRole"
      Principal = { AWS = "arn:aws:iam::${var.workload_account_ids[each.value.env]}:root" }
      Condition = {
        ArnEquals = {
          "aws:PrincipalArn" = "arn:aws:iam::${var.workload_account_ids[each.value.env]}:role/${each.key}-deploy"
        }
      }
    }]
  })
}

resource "aws_iam_role_policy" "secrets_read" {
  for_each = local.secret_readers
  provider = aws.shared

  name = "read-secrets"
  role = aws_iam_role.secrets_read[each.key].id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect   = "Allow"
        Action   = ["ssm:GetParameter", "ssm:GetParameters"]
        Resource = "arn:aws:ssm:${var.secrets_region}:${var.shared_account_id}:parameter/mdg/${each.value.service}/${each.value.env}/*"
      },
      {
        Effect    = "Allow"
        Action    = "ssm:PutParameter"
        Resource  = "arn:aws:ssm:${var.secrets_region}:${var.shared_account_id}:parameter/mdg/${each.value.service}/${each.value.env}/*"
        Condition = { StringNotEquals = { "ssm:Overwrite" = "true" } } # create only
      },
    ]
  })
}
