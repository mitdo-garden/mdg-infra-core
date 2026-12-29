# One secret per service and env: mdg/<service>/<env>, a JSON object with all its values. This creates it empty.
# Each service lists the names in its .infra folder, and people enter the values in AWS.
# ECS in dev and prd reads it here directly, so the values exist in no other account.
locals {
  service_secrets = {
    for pair in setproduct(keys(var.workload_account_ids), keys(local.services)) :
    "mdg-${pair[0]}-${pair[1]}" => {
      name    = "mdg/${pair[1]}/${pair[0]}"
      account = var.workload_account_ids[pair[0]]
    }
  }
}

# The default key of Secrets Manager cannot be used from another account
resource "aws_kms_key" "secrets" {
  provider = aws.secrets

  description         = "Secrets of the services (mdg/<service>/<env>)"
  enable_key_rotation = true

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid       = "ManagedByThisAccount"
        Effect    = "Allow"
        Principal = { AWS = "arn:aws:iam::${var.shared_account_id}:root" }
        Action    = "kms:*"
        Resource  = "*"
      },
      {
        Sid       = "EcsReadsSecrets" # which secret each role may read is in the policy of the secret
        Effect    = "Allow"
        Principal = { AWS = [for id in distinct(values(var.workload_account_ids)) : "arn:aws:iam::${id}:root"] }
        Action    = "kms:Decrypt"
        Resource  = "*"
        Condition = {
          StringEquals = { "kms:ViaService" = "secretsmanager.${var.secrets_region}.amazonaws.com" }
          ArnLike      = { "aws:PrincipalArn" = [for id in distinct(values(var.workload_account_ids)) : "arn:aws:iam::${id}:role/mdg-*-execution"] }
        }
      },
    ]
  })
}

resource "aws_kms_alias" "secrets" {
  provider = aws.secrets

  name          = "alias/mdg-service-secrets"
  target_key_id = aws_kms_key.secrets.key_id
}

resource "aws_secretsmanager_secret" "service" {
  for_each = local.service_secrets
  provider = aws.secrets

  name        = each.value.name
  description = "Values of the secrets of ${each.key}. Read by ECS when a task starts"
  kms_key_id  = aws_kms_key.secrets.arn
}

# Only ECS of the same service and env, through its execution role
resource "aws_secretsmanager_secret_policy" "service" {
  for_each = local.service_secrets
  provider = aws.secrets

  secret_arn = aws_secretsmanager_secret.service[each.key].arn

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { AWS = "arn:aws:iam::${each.value.account}:root" }
      Action    = "secretsmanager:GetSecretValue"
      Resource  = "*"
      Condition = { ArnEquals = { "aws:PrincipalArn" = "arn:aws:iam::${each.value.account}:role/${each.key}-execution" } }
    }]
  })
}

# The pipeline of each service adds new names to its own secret, and checks that every name has a value
resource "aws_iam_role" "secrets_read" {
  for_each = local.service_secrets
  provider = aws.shared

  name = "${each.key}-secrets-read"

  # Only the deploy role of the same service and env
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Action    = "sts:AssumeRole"
      Principal = { AWS = "arn:aws:iam::${each.value.account}:root" }
      Condition = {
        ArnEquals = {
          "aws:PrincipalArn" = "arn:aws:iam::${each.value.account}:role/${each.key}-deploy"
        }
      }
    }]
  })
}

resource "aws_iam_role_policy" "secrets_read" {
  for_each = local.service_secrets
  provider = aws.shared

  name = "read-secrets"
  role = aws_iam_role.secrets_read[each.key].id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "secretsmanager:DescribeSecret",
          "secretsmanager:GetResourcePolicy",
          "secretsmanager:GetSecretValue",
          "secretsmanager:PutSecretValue",
        ]
        Resource = aws_secretsmanager_secret.service[each.key].arn
      },
      {
        Effect    = "Allow"
        Action    = ["kms:Decrypt", "kms:GenerateDataKey"]
        Resource  = aws_kms_key.secrets.arn
        Condition = { StringEquals = { "kms:EncryptionContext:SecretARN" = aws_secretsmanager_secret.service[each.key].arn } }
      },
    ]
  })
}
