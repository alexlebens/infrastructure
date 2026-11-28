# ==============================================================================
# Secrets read from OpenBao (KV v2, mount "secret")
#
#   <id>/garage/token            admin             Garage admin API token (tiers a-c)
#   cs01bb/s3/keys/admin         AWS_ACCESS_KEY_ID, AWS_SECRET_ACCESS_KEY   Backblaze B2
#   volsync/restic/<id>          RESTIC_PASSWORD   per-tier VolSync restic password
#
# <id> is the 6-character host id (ps02sn, cl01tl, ps10rp, cs01bb).
# Garage S3 admin keys are not read from OpenBao; they are managed here
# (garage_key.*_admin).
# ==============================================================================

locals {
  s3_ids = {
    a = "ps02sn"
    b = "cl01tl"
    c = "ps10rp"
    d = "cs01bb"
  }
}

data "vault_kv_secret_v2" "garage_token" {
  for_each = { for t, id in local.s3_ids : t => id if t != "d" }
  mount    = "secret"
  name     = "${each.value}/garage/token"
}

ephemeral "vault_kv_secret_v2" "b2_admin" {
  mount = "secret"
  name  = "cs01bb/s3/keys/admin"
}

data "vault_kv_secret_v2" "restic" {
  for_each = local.s3_ids
  mount    = "secret"
  name     = "volsync/restic/${each.value}"
}

locals {
  garage_tokens   = { for t, d in data.vault_kv_secret_v2.garage_token : t => d.data["admin"] }
  restic_password = { for t, d in data.vault_kv_secret_v2.restic : t => d.data["RESTIC_PASSWORD"] }
}
