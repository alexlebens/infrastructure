terraform {
  required_version = ">= 1.8.0"

  backend "http" {
    address  = "https://gitea.alexlebens.dev/api/packages/alexlebens/terraform/state/harbor"
    username = "alexlebens"
  }

  required_providers {
    harbor = {
      source  = "goharbor/harbor"
      version = "3.13.0"
    }
    vault = {
      source  = "hashicorp/vault"
      version = "5.14.0"
    }
  }
}
