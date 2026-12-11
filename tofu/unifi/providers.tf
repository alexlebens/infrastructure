provider "vault" {
  address          = var.openbao_address
  token            = var.openbao_token
  skip_child_token = true
}

# Expected keys: api_key (UniFi local admin API key with Network write access)
ephemeral "vault_kv_secret_v2" "unifi" {
  mount = "secret"
  name  = "nw01un/tofu"
}

provider "unifi" {
  api_url        = var.unifi_url
  api_key        = ephemeral.vault_kv_secret_v2.unifi.data["api_key"]
  allow_insecure = true # UDM-Pro uses a self-signed certificate
  site           = "default"
}
