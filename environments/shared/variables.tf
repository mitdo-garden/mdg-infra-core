variable "shared_account_id" {
  type        = string
  description = "Holds the images and the service secrets"
  default     = "515048575106"
}

variable "workload_account_ids" {
  type        = map(string)
  description = "The account each env runs in"
  default = {
    dev = "276084501312"
    prd = "276084501312"
  }
}

variable "secrets_region" {
  type        = string
  description = "Where the service secrets are kept, the same region as the services"
  default     = "eu-central-1"
}
