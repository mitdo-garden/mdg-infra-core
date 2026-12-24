terraform {
  required_version = ">= 1.10.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.80"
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
  allowed_account_ids = ["515048575106"]

  default_tags {
    tags = {
      Project     = "mdg"
      Environment = "shared"
      ManagedBy   = "terraform"
    }
  }
}
