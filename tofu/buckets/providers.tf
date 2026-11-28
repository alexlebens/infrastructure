# ==============================================================================
# Garage HQ Providers
# ==============================================================================

# Tier A: (ps02sn)
provider "garage" {
  alias  = "a_ps02sn"
  host   = local.s3_tiers.a.admin.host
  scheme = local.s3_tiers.a.admin.scheme
  token  = var.garage_a_ps02sn_token
}

# Tier B: (cl01tl - garage-b)
provider "garage" {
  alias  = "b_cl01tl"
  host   = local.s3_tiers.b.admin.host
  scheme = local.s3_tiers.b.admin.scheme
  token  = var.garage_b_cl01tl_token
}

# Tier C: (ps10rp)
provider "garage" {
  alias  = "c_ps10rp"
  host   = local.s3_tiers.c.admin.host
  scheme = local.s3_tiers.c.admin.scheme
  token  = var.garage_c_ps10rp_token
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
    s3 = var.garage_a_ps02sn_s3_endpoint
  }
  skip_credentials_validation = true
  skip_requesting_account_id  = true
  skip_metadata_api_check     = true
  skip_region_validation      = true
  s3_use_path_style           = true
  access_key                  = var.garage_a_ps02sn_admin_access_key != "" ? var.garage_a_ps02sn_admin_access_key : "mock_access_key"
  secret_key                  = var.garage_a_ps02sn_admin_secret_key != "" ? var.garage_a_ps02sn_admin_secret_key : "mock_secret_key"
}

# Tier B: (cl01tl - garage-b) S3 API
provider "aws" {
  alias  = "b_cl01tl"
  region = "garage"
  endpoints {
    s3 = var.garage_b_cl01tl_s3_endpoint
  }
  skip_credentials_validation = true
  skip_requesting_account_id  = true
  skip_metadata_api_check     = true
  skip_region_validation      = true
  s3_use_path_style           = true
  access_key                  = var.garage_b_cl01tl_admin_access_key != "" ? var.garage_b_cl01tl_admin_access_key : "mock_access_key"
  secret_key                  = var.garage_b_cl01tl_admin_secret_key != "" ? var.garage_b_cl01tl_admin_secret_key : "mock_secret_key"
}

# Tier C: (ps10rp) S3 API
provider "aws" {
  alias  = "c_ps10rp"
  region = "garage"
  endpoints {
    s3 = var.garage_c_ps10rp_s3_endpoint
  }
  skip_credentials_validation = true
  skip_requesting_account_id  = true
  skip_metadata_api_check     = true
  skip_region_validation      = true
  s3_use_path_style           = true
  access_key                  = var.garage_c_ps10rp_admin_access_key != "" ? var.garage_c_ps10rp_admin_access_key : "mock_access_key"
  secret_key                  = var.garage_c_ps10rp_admin_secret_key != "" ? var.garage_c_ps10rp_admin_secret_key : "mock_secret_key"
}

# ==============================================================================
# Backblaze B2
# ==============================================================================

# Tier D: (cs01bb) B2 API
provider "b2" {
  application_key_id = var.backblaze_d_cs01bb_access_key_id != "" ? var.backblaze_d_cs01bb_access_key_id : "mock_access_key"
  application_key    = var.backblaze_d_cs01bb_secret_access_key != "" ? var.backblaze_d_cs01bb_secret_access_key : "mock_secret_key"
}
