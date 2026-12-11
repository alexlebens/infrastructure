terraform {
  required_version = ">= 1.8.0"

  backend "http" {
    address  = "https://gitea.alexlebens.dev/api/packages/alexlebens/terraform/state/unifi"
    username = "alexlebens"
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
