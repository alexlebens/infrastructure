terraform {
  required_version = ">= 1.8.0"

  backend "http" {
    address        = "https://gitlab.alexlebens.dev/api/v4/projects/44/terraform/state/s3-buckets"
    lock_address   = "https://gitlab.alexlebens.dev/api/v4/projects/44/terraform/state/s3-buckets/lock"
    unlock_address = "https://gitlab.alexlebens.dev/api/v4/projects/44/terraform/state/s3-buckets/lock"
    lock_method    = "POST"
    unlock_method  = "DELETE"
    retry_wait_min = 5
  }

  required_providers {
    garage = {
      source  = "registry.terraform.io/arsolitt/garagehq"
      version = "1.3.1"
    }
    aws = {
      source  = "hashicorp/aws"
      version = "6.75.0"
    }
    b2 = {
      source  = "Backblaze/b2"
      version = "0.15.0"
    }
    vault = {
      source  = "hashicorp/vault"
      version = "5.14.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "3.9.1"
    }
  }
}
