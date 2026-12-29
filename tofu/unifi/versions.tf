terraform {
  required_version = ">= 1.8.0"

  backend "http" {
    address        = "https://gitlab.alexlebens.dev/api/v4/projects/44/terraform/state/unifi"
    lock_address   = "https://gitlab.alexlebens.dev/api/v4/projects/44/terraform/state/unifi/lock"
    unlock_address = "https://gitlab.alexlebens.dev/api/v4/projects/44/terraform/state/unifi/lock"
    lock_method    = "POST"
    unlock_method  = "DELETE"
    retry_wait_min = 5
  }

  required_providers {
    unifi = {
      source  = "filipowm/unifi"
      version = "1.1.0"
    }
    vault = {
      source  = "hashicorp/vault"
      version = "5.14.0"
    }
  }
}
