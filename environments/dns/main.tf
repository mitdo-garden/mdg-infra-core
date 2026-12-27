# DNS zone for the load balancers. Hostinger keeps mitdo.cloud and hands aws.mitdo.cloud over to this zone.
# dev and prd add their own record to it, so a recreated load balancer needs no change in Hostinger.
#
# Run by hand, once. The pipeline never runs this folder, so "destroy all" keeps the zone.
# A new zone would get new name servers, and Hostinger would have to be updated.
variable "profile" {
  type        = string
  description = "AWS CLI profile of the shared account"
  default     = "src"
}

terraform {
  required_version = ">= 1.15.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.80"
    }
  }

  backend "s3" {
    bucket       = "mdg-org-terraform-infra-state-shared"
    key          = "core/dns/terraform.tfstate"
    region       = "ap-southeast-1"
    encrypt      = true
    use_lockfile = true
  }
}

# The account of dev and prd, because their pipelines write the records
provider "aws" {
  region              = "eu-central-1"
  profile             = var.profile
  allowed_account_ids = ["276084501312"]

  assume_role {
    role_arn = "arn:aws:iam::276084501312:role/MdgOrgAccountAccessRole"
  }

  default_tags {
    tags = {
      Project     = "mdg"
      Environment = "shared"
      ManagedBy   = "terraform"
    }
  }
}

resource "aws_route53_zone" "this" {
  name    = "aws.mitdo.cloud"
  comment = "Load balancer names of mdg. Delegated from Hostinger."

  lifecycle {
    prevent_destroy = true
  }
}

# Add each one in Hostinger as an NS record named "aws"
output "name_servers" {
  value = aws_route53_zone.this.name_servers
}
