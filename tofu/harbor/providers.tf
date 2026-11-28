provider "vault" {
  address          = var.openbao_address
  token            = var.openbao_token
  skip_child_token = true
}

ephemeral "vault_kv_secret_v2" "harbor" {
  mount = "secret"
  name  = "cl01tl/harbor/tofu"
}

provider "harbor" {
  url      = var.harbor_url
  username = ephemeral.vault_kv_secret_v2.harbor.data["username"]
  password = ephemeral.vault_kv_secret_v2.harbor.data["password"]
}
