variable "region" {
  type        = string
  description = "AWS region of prd"
  default     = "eu-central-1"
}

# Tag of mdg-infra-terraform-modules used by every module in prd. Change it here to upgrade.
variable "modules_version" {
  type    = string
  default = "v0.18.0"
  const   = true # allows use in module sources
}

terraform {
  required_version = ">= 1.15.0" # const variables

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.80"
    }
  }

  backend "s3" {
    bucket       = "mdg-org-terraform-infra-state-shared"
    key          = "core/prd/terraform.tfstate"
    region       = "ap-southeast-1"
    encrypt      = true
    use_lockfile = true
  }
}

provider "aws" {
  alias               = "prd"
  region              = var.region
  allowed_account_ids = ["276084501312"]

  default_tags {
    tags = {
      Project     = "mdg"
      Environment = "prd"
      ManagedBy   = "terraform"
    }
  }
}
