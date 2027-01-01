# The token is read from the GITLAB_TOKEN environment variable (an api-scoped token).
# Creating/managing bot users and PATs requires an admin-scoped token.
provider "gitlab" {
  base_url = var.gitlab_url
}

# ==============================================================================
# OpenBao / Vault Provider
# ==============================================================================

provider "vault" {
  address          = var.openbao_address
  token            = var.openbao_token
  skip_child_token = true
}
