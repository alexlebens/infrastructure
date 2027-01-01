terraform {
  required_version = ">= 1.8.0"

  backend "http" {
    address        = "https://gitlab.alexlebens.dev/api/v4/projects/44/terraform/state/gitlab"
    lock_address   = "https://gitlab.alexlebens.dev/api/v4/projects/44/terraform/state/gitlab/lock"
    unlock_address = "https://gitlab.alexlebens.dev/api/v4/projects/44/terraform/state/gitlab/lock"
    lock_method    = "POST"
    unlock_method  = "DELETE"
    retry_wait_min = 5
  }

  required_providers {
    gitlab = {
      source  = "gitlabhq/gitlab"
      version = "19.7.0"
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
