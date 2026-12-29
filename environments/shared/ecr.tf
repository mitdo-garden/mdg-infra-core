# Central Amazon ECR: one repository per file in services/.
locals {
  repositories  = [for name in keys(local.services) : "mdg/${name}"]
  pull_accounts = distinct(values(var.workload_account_ids)) # dev and prd
}

resource "aws_ecr_repository" "this" {
  provider = aws.shared

  for_each = toset(local.repositories)

  name                 = each.value
  image_tag_mutability = "IMMUTABLE"
  force_delete         = true # removing a service, or destroying shared, also deletes its images

  image_scanning_configuration {
    scan_on_push = true
  }
}

resource "aws_ecr_repository_policy" "pull" {
  provider = aws.shared

  for_each = aws_ecr_repository.this

  repository = each.value.name
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Sid       = "AllowWorkloadAccountsPull"
      Effect    = "Allow"
      Principal = { AWS = [for id in local.pull_accounts : "arn:aws:iam::${id}:root"] }
      Action = [
        "ecr:BatchCheckLayerAvailability",
        "ecr:BatchGetImage",
        "ecr:GetDownloadUrlForLayer"
      ]
    }]
  })
}
