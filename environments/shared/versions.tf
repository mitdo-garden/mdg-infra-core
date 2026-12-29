# Tag of mdg-infra-terraform-modules used by every module in shared. Change it here to upgrade.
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
    github = {
      source  = "integrations/github"
      version = "~> 6.0"
    }
    tls = {
      source  = "hashicorp/tls"
      version = "~> 4.0"
    }
  }

  backend "s3" {
    bucket       = "mdg-org-terraform-infra-state-shared"
    key          = "core/shared/terraform.tfstate"
    region       = "ap-southeast-1"
    encrypt      = true
    use_lockfile = true
  }
}

provider "aws" {
  alias               = "shared"
  region              = "ap-southeast-1"
  allowed_account_ids = [var.shared_account_id]

  default_tags {
    tags = {
      Project     = "mdg"
      Environment = "shared"
      ManagedBy   = "terraform"
    }
  }
}

# Only here so Terraform can delete the unused Secrets Manager secrets and their key. Remove it after that run.
provider "aws" {
  alias               = "secrets"
  region              = var.secrets_region
  allowed_account_ids = [var.shared_account_id]

  default_tags {
    tags = {
      Project     = "mdg"
      Environment = "shared"
      ManagedBy   = "terraform"
    }
  }
}

# Uses the PLATFORM_GITHUB_TOKEN secret of this repo
provider "github" {
  owner = "mitdo-garden"
}
