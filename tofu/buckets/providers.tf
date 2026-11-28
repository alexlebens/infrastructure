# ==============================================================================
# Garage HQ Providers
# ==============================================================================

# Tier A: (ps02sn)
provider "garage" {
  alias  = "a_ps02sn"
  host   = local.s3_tiers.a.admin.host
  scheme = local.s3_tiers.a.admin.scheme
  token  = local.garage_tokens.a
}

# Tier B: (cl01tl - garage-b)
provider "garage" {
  alias  = "b_cl01tl"
  host   = local.s3_tiers.b.admin.host
  scheme = local.s3_tiers.b.admin.scheme
  token  = local.garage_tokens.b
}

# Tier C: (ps10rp)
provider "garage" {
  alias  = "c_ps10rp"
  host   = local.s3_tiers.c.admin.host
  scheme = local.s3_tiers.c.admin.scheme
  token  = local.garage_tokens.c
}

# ==============================================================================
# OpenBao / Vault Provider
# ==============================================================================

provider "vault" {
  address          = var.openbao_address
  token            = var.openbao_token
  skip_child_token = true
}

# ==============================================================================
# AWS S3 API Providers (for CORS, Website, etc)
# ==============================================================================

# Tier A: (ps02sn) S3 API
provider "aws" {
  alias  = "a_ps02sn"
  region = "garage"
  endpoints {
    s3 = local.s3_tiers.a.api_endpoint
  }
  skip_credentials_validation = true
  skip_requesting_account_id  = true
  skip_metadata_api_check     = true
  skip_region_validation      = true
  s3_use_path_style           = true
  access_key                  = garage_key.a_ps02sn_admin.access_key_id
  secret_key                  = garage_key.a_ps02sn_admin.secret_access_key
}

# Tier B: (cl01tl - garage-b) S3 API
provider "aws" {
  alias  = "b_cl01tl"
  region = "garage"
  endpoints {
    s3 = local.s3_tiers.b.api_endpoint
  }
  skip_credentials_validation = true
  skip_requesting_account_id  = true
  skip_metadata_api_check     = true
  skip_region_validation      = true
  s3_use_path_style           = true
  access_key                  = garage_key.b_cl01tl_admin.access_key_id
  secret_key                  = garage_key.b_cl01tl_admin.secret_access_key
}

# Tier C: (ps10rp) S3 API
provider "aws" {
  alias  = "c_ps10rp"
  region = "garage"
  endpoints {
    s3 = local.s3_tiers.c.api_endpoint
  }
  skip_credentials_validation = true
  skip_requesting_account_id  = true
  skip_metadata_api_check     = true
  skip_region_validation      = true
  s3_use_path_style           = true
  access_key                  = garage_key.c_ps10rp_admin.access_key_id
  secret_key                  = garage_key.c_ps10rp_admin.secret_access_key
}

# ==============================================================================
# Backblaze B2
# ==============================================================================

# Tier D: (cs01bb) B2 API
provider "b2" {
  application_key_id = ephemeral.vault_kv_secret_v2.b2_admin.data["AWS_ACCESS_KEY_ID"]
  application_key    = ephemeral.vault_kv_secret_v2.b2_admin.data["AWS_SECRET_ACCESS_KEY"]
}
