# ==============================================================================
# Tier A: (ps02sn)
# ==============================================================================

# --- Buckets ---

resource "garage_bucket" "a_ps02sn" {
  provider     = garage.a_ps02sn
  for_each     = local.a_ps02sn_buckets
  global_alias = each.value.bucket_name

  dynamic "website_access" {
    for_each = (each.value.target == "a_ps02sn" && each.value.website.enabled) ? [each.value.website] : []
    content {
      enabled        = true
      index_document = website_access.value.index_document
      error_document = website_access.value.error_document
    }
  }
}

resource "garage_key" "a_ps02sn" {
  provider = garage.a_ps02sn
  for_each = local.a_ps02sn_buckets
  name     = "${each.value.bucket_name}-key"
}

resource "garage_bucket_key" "a_ps02sn" {
  provider      = garage.a_ps02sn
  for_each      = local.a_ps02sn_buckets
  bucket_id     = garage_bucket.a_ps02sn[each.key].id
  access_key_id = garage_key.a_ps02sn[each.key].access_key_id
  read          = true
  write         = true
  owner         = true
}

# --- Instance Keys ---

resource "garage_key" "a_ps02sn_admin" {
  provider = garage.a_ps02sn
  name     = "admin-key"
}

resource "garage_bucket_key" "a_ps02sn_admin" {
  provider      = garage.a_ps02sn
  for_each      = local.a_ps02sn_buckets
  bucket_id     = garage_bucket.a_ps02sn[each.key].id
  access_key_id = garage_key.a_ps02sn_admin.access_key_id
  read          = true
  write         = true
  owner         = true
}

resource "garage_key" "a_ps02sn_read" {
  provider = garage.a_ps02sn
  name     = "read-key"
}

resource "garage_bucket_key" "a_ps02sn_read" {
  provider      = garage.a_ps02sn
  for_each      = local.a_ps02sn_buckets
  bucket_id     = garage_bucket.a_ps02sn[each.key].id
  access_key_id = garage_key.a_ps02sn_read.access_key_id
  read          = true
  write         = false
  owner         = false
}

# --- CORS ---

resource "aws_s3_bucket_cors_configuration" "a_ps02sn" {
  provider = aws.a_ps02sn
  for_each = local.cors_a_ps02sn_buckets
  bucket   = garage_bucket.a_ps02sn[each.key].global_alias

  cors_rule {
    allowed_headers = each.value.cors.allowed_headers
    allowed_methods = each.value.cors.allowed_methods
    allowed_origins = each.value.cors.allowed_origins
    expose_headers  = each.value.cors.expose_headers
    max_age_seconds = each.value.cors.max_age_seconds
  }
}

# ==============================================================================
# Tier B: (cl01tl - garage-b)
# ==============================================================================

# --- Buckets ---

resource "garage_bucket" "b_cl01tl" {
  provider     = garage.b_cl01tl
  for_each     = local.b_cl01tl_buckets
  global_alias = each.value.bucket_name

  dynamic "website_access" {
    for_each = (each.value.target == "b_cl01tl" && each.value.website.enabled) ? [each.value.website] : []
    content {
      enabled        = true
      index_document = website_access.value.index_document
      error_document = website_access.value.error_document
    }
  }
}

resource "garage_key" "b_cl01tl" {
  provider = garage.b_cl01tl
  for_each = local.b_cl01tl_buckets
  name     = "${each.value.bucket_name}-key"
}

resource "garage_bucket_key" "b_cl01tl" {
  provider      = garage.b_cl01tl
  for_each      = local.b_cl01tl_buckets
  bucket_id     = garage_bucket.b_cl01tl[each.key].id
  access_key_id = garage_key.b_cl01tl[each.key].access_key_id
  read          = true
  write         = true
  owner         = true
}

# --- Instance Keys ---

resource "garage_key" "b_cl01tl_admin" {
  provider = garage.b_cl01tl
  name     = "admin-key"
}

resource "garage_bucket_key" "b_cl01tl_admin" {
  provider      = garage.b_cl01tl
  for_each      = local.b_cl01tl_buckets
  bucket_id     = garage_bucket.b_cl01tl[each.key].id
  access_key_id = garage_key.b_cl01tl_admin.access_key_id
  read          = true
  write         = true
  owner         = true
}

resource "garage_key" "b_cl01tl_read" {
  provider = garage.b_cl01tl
  name     = "read-key"
}

resource "garage_bucket_key" "b_cl01tl_read" {
  provider      = garage.b_cl01tl
  for_each      = local.b_cl01tl_buckets
  bucket_id     = garage_bucket.b_cl01tl[each.key].id
  access_key_id = garage_key.b_cl01tl_read.access_key_id
  read          = true
  write         = false
  owner         = false
}

# --- CORS ---

resource "aws_s3_bucket_cors_configuration" "b_cl01tl" {
  provider = aws.b_cl01tl
  for_each = local.cors_b_cl01tl_buckets
  bucket   = garage_bucket.b_cl01tl[each.key].global_alias

  cors_rule {
    allowed_headers = each.value.cors.allowed_headers
    allowed_methods = each.value.cors.allowed_methods
    allowed_origins = each.value.cors.allowed_origins
    expose_headers  = each.value.cors.expose_headers
    max_age_seconds = each.value.cors.max_age_seconds
  }
}

# ==============================================================================
# Tier C: (ps10rp)
# ==============================================================================

# --- Buckets ---

resource "garage_bucket" "c_ps10rp" {
  provider     = garage.c_ps10rp
  for_each     = local.c_ps10rp_buckets
  global_alias = each.value.bucket_name
}

resource "garage_key" "c_ps10rp" {
  provider = garage.c_ps10rp
  for_each = local.c_ps10rp_buckets
  name     = "${each.value.bucket_name}-key"
}

resource "garage_bucket_key" "c_ps10rp" {
  provider      = garage.c_ps10rp
  for_each      = local.c_ps10rp_buckets
  bucket_id     = garage_bucket.c_ps10rp[each.key].id
  access_key_id = garage_key.c_ps10rp[each.key].access_key_id
  read          = true
  write         = true
  owner         = true
}

# --- Instance Keys ---

resource "garage_key" "c_ps10rp_admin" {
  provider = garage.c_ps10rp
  name     = "admin-key"
}

resource "garage_bucket_key" "c_ps10rp_admin" {
  provider      = garage.c_ps10rp
  for_each      = local.c_ps10rp_buckets
  bucket_id     = garage_bucket.c_ps10rp[each.key].id
  access_key_id = garage_key.c_ps10rp_admin.access_key_id
  read          = true
  write         = true
  owner         = true
}

resource "garage_key" "c_ps10rp_read" {
  provider = garage.c_ps10rp
  name     = "read-key"
}

resource "garage_bucket_key" "c_ps10rp_read" {
  provider      = garage.c_ps10rp
  for_each      = local.c_ps10rp_buckets
  bucket_id     = garage_bucket.c_ps10rp[each.key].id
  access_key_id = garage_key.c_ps10rp_read.access_key_id
  read          = true
  write         = false
  owner         = false
}

# ==============================================================================
# Tier D: (cs01bb)
# ==============================================================================

# --- Buckets ---

resource "b2_bucket" "d_cs01bb" {
  for_each    = local.d_cs01bb_buckets
  bucket_name = each.value.backups.d_cs01bb.destination_bucket
  bucket_type = "allPrivate"

  dynamic "lifecycle_rules" {
    for_each = (
      each.value.backups.d_cs01bb.lifecycle.disable_versioning ||
      each.value.backups.d_cs01bb.lifecycle.days_from_uploading_to_hiding != null
    ) ? [1] : []
    content {
      file_name_prefix              = ""
      days_from_uploading_to_hiding = each.value.backups.d_cs01bb.lifecycle.days_from_uploading_to_hiding
      days_from_hiding_to_deleting  = each.value.backups.d_cs01bb.lifecycle.days_from_hiding_to_deleting
    }
  }

  lifecycle {
    ignore_changes = [
      bucket_type,
      file_lock_configuration,
      default_server_side_encryption,
    ]
  }
}

# --- Instance Keys ---

resource "b2_application_key" "d_cs01bb" {
  for_each     = local.d_cs01bb_buckets
  key_name     = "${each.value.backups.d_cs01bb.destination_bucket}-key"
  capabilities = ["listBuckets", "listFiles", "readFiles", "writeFiles", "deleteFiles"]
  bucket_ids   = [b2_bucket.d_cs01bb[each.key].id]
}

resource "b2_application_key" "d_cs01bb_admin" {
  key_name     = "s3-d-admin-key"
  capabilities = ["listBuckets", "listFiles", "readFiles", "writeFiles", "deleteFiles"]
}

resource "b2_application_key" "d_cs01bb_read" {
  key_name     = "s3-d-read-key"
  capabilities = ["listBuckets", "listFiles", "readFiles"]
}

# ==============================================================================
# OpenBao (Vault KV) S3 Registry
#
# Tier-letter based discovery (mount "secret"):
# - s3/<tier>/config            ENDPOINT, REGION, AWS_REGION, PATH_STYLE
# - s3/<tier>/keys/<dataset>    BUCKET_NAME, AWS_ACCESS_KEY_ID, AWS_SECRET_ACCESS_KEY, AWS_REGION (+ RESTIC_PASSWORD for volsync)
# - s3/<tier>/keys/admin|read   AWS_ACCESS_KEY_ID, AWS_SECRET_ACCESS_KEY, ACCESS_KEY_ID, ACCESS_SECRET_KEY, AWS_REGION
# - s3/<tier>/token/admin       ADMIN_TOKEN (Garage admin API; tiers a-c)
# ==============================================================================

locals {
  # Dataset keys by "<tier>/<dataset>". Names (non-sensitive, used for for_each)
  # and payloads (sensitive data_json) are kept in separate maps.
  s3_dataset_names = merge(
    { for k, b in local.a_ps02sn_buckets : "a/${k}" => b.bucket_name },
    { for k, b in local.b_cl01tl_buckets : "b/${k}" => b.bucket_name },
    { for k, b in local.c_ps10rp_buckets : "c/${k}" => b.bucket_name },
    { for k, b in local.d_cs01bb_buckets : "d/${k}" => b.bucket_name },
  )

  s3_dataset_payloads = merge(
    {
      for k, b in local.a_ps02sn_buckets : "a/${k}" => jsonencode(merge(
        {
          BUCKET_NAME           = b.bucket_name
          AWS_ACCESS_KEY_ID     = garage_key.a_ps02sn[k].access_key_id
          AWS_SECRET_ACCESS_KEY = garage_key.a_ps02sn[k].secret_access_key
          AWS_REGION            = local.s3_tiers.a.region
        },
        (k == "volsync" || startswith(b.bucket_name, "volsync")) && contains(keys(local.volsync_tiers), "a") ? {
          RESTIC_PASSWORD = local.restic_password["a"]
        } : {}
      ))
    },
    {
      for k, b in local.b_cl01tl_buckets : "b/${k}" => jsonencode(merge(
        {
          BUCKET_NAME           = b.bucket_name
          AWS_ACCESS_KEY_ID     = garage_key.b_cl01tl[k].access_key_id
          AWS_SECRET_ACCESS_KEY = garage_key.b_cl01tl[k].secret_access_key
          AWS_REGION            = local.s3_tiers.b.region
        },
        (k == "volsync" || startswith(b.bucket_name, "volsync")) && contains(keys(local.volsync_tiers), "b") ? {
          RESTIC_PASSWORD = local.restic_password["b"]
        } : {}
      ))
    },
    {
      for k, b in local.c_ps10rp_buckets : "c/${k}" => jsonencode(merge(
        {
          BUCKET_NAME           = b.bucket_name
          AWS_ACCESS_KEY_ID     = garage_key.c_ps10rp[k].access_key_id
          AWS_SECRET_ACCESS_KEY = garage_key.c_ps10rp[k].secret_access_key
          AWS_REGION            = local.s3_tiers.c.region
        },
        (k == "volsync" || startswith(b.bucket_name, "volsync")) && contains(keys(local.volsync_tiers), "c") ? {
          RESTIC_PASSWORD = local.restic_password["c"]
        } : {}
      ))
    },
    {
      for k, b in local.d_cs01bb_buckets : "d/${k}" => jsonencode(merge(
        {
          BUCKET_NAME           = b.backups.d_cs01bb.destination_bucket
          AWS_ACCESS_KEY_ID     = b2_application_key.d_cs01bb[k].application_key_id
          AWS_SECRET_ACCESS_KEY = b2_application_key.d_cs01bb[k].application_key
          AWS_REGION            = local.s3_tiers.d.region
        },
        (k == "volsync" || startswith(b.bucket_name, "volsync") || startswith(b.backups.d_cs01bb.destination_bucket, "volsync")) && contains(keys(local.volsync_tiers), "d") ? {
          RESTIC_PASSWORD = local.restic_password["d"]
        } : {}
      ))
    },
  )

  s3_instance_payloads = {
    "a/admin" = jsonencode({
      AWS_ACCESS_KEY_ID     = garage_key.a_ps02sn_admin.access_key_id
      AWS_SECRET_ACCESS_KEY = garage_key.a_ps02sn_admin.secret_access_key
      ACCESS_KEY_ID         = garage_key.a_ps02sn_admin.access_key_id
      ACCESS_SECRET_KEY     = garage_key.a_ps02sn_admin.secret_access_key
      AWS_REGION            = local.s3_tiers.a.region
    })
    "a/read" = jsonencode({
      AWS_ACCESS_KEY_ID     = garage_key.a_ps02sn_read.access_key_id
      AWS_SECRET_ACCESS_KEY = garage_key.a_ps02sn_read.secret_access_key
      ACCESS_KEY_ID         = garage_key.a_ps02sn_read.access_key_id
      ACCESS_SECRET_KEY     = garage_key.a_ps02sn_read.secret_access_key
      AWS_REGION            = local.s3_tiers.a.region
    })
    "b/admin" = jsonencode({
      AWS_ACCESS_KEY_ID     = garage_key.b_cl01tl_admin.access_key_id
      AWS_SECRET_ACCESS_KEY = garage_key.b_cl01tl_admin.secret_access_key
      ACCESS_KEY_ID         = garage_key.b_cl01tl_admin.access_key_id
      ACCESS_SECRET_KEY     = garage_key.b_cl01tl_admin.secret_access_key
      AWS_REGION            = local.s3_tiers.b.region
    })
    "b/read" = jsonencode({
      AWS_ACCESS_KEY_ID     = garage_key.b_cl01tl_read.access_key_id
      AWS_SECRET_ACCESS_KEY = garage_key.b_cl01tl_read.secret_access_key
      ACCESS_KEY_ID         = garage_key.b_cl01tl_read.access_key_id
      ACCESS_SECRET_KEY     = garage_key.b_cl01tl_read.secret_access_key
      AWS_REGION            = local.s3_tiers.b.region
    })
    "c/admin" = jsonencode({
      AWS_ACCESS_KEY_ID     = garage_key.c_ps10rp_admin.access_key_id
      AWS_SECRET_ACCESS_KEY = garage_key.c_ps10rp_admin.secret_access_key
      ACCESS_KEY_ID         = garage_key.c_ps10rp_admin.access_key_id
      ACCESS_SECRET_KEY     = garage_key.c_ps10rp_admin.secret_access_key
      AWS_REGION            = local.s3_tiers.c.region
    })
    "c/read" = jsonencode({
      AWS_ACCESS_KEY_ID     = garage_key.c_ps10rp_read.access_key_id
      AWS_SECRET_ACCESS_KEY = garage_key.c_ps10rp_read.secret_access_key
      ACCESS_KEY_ID         = garage_key.c_ps10rp_read.access_key_id
      ACCESS_SECRET_KEY     = garage_key.c_ps10rp_read.secret_access_key
      AWS_REGION            = local.s3_tiers.c.region
    })
    "d/admin" = jsonencode({
      AWS_ACCESS_KEY_ID     = b2_application_key.d_cs01bb_admin.application_key_id
      AWS_SECRET_ACCESS_KEY = b2_application_key.d_cs01bb_admin.application_key
      ACCESS_KEY_ID         = b2_application_key.d_cs01bb_admin.application_key_id
      ACCESS_SECRET_KEY     = b2_application_key.d_cs01bb_admin.application_key
      AWS_REGION            = local.s3_tiers.d.region
    })
    "d/read" = jsonencode({
      AWS_ACCESS_KEY_ID     = b2_application_key.d_cs01bb_read.application_key_id
      AWS_SECRET_ACCESS_KEY = b2_application_key.d_cs01bb_read.application_key
      ACCESS_KEY_ID         = b2_application_key.d_cs01bb_read.application_key_id
      ACCESS_SECRET_KEY     = b2_application_key.d_cs01bb_read.application_key
      AWS_REGION            = local.s3_tiers.d.region
    })
  }
}

resource "vault_kv_secret_v2" "s3_config" {
  for_each = local.s3_tiers
  mount    = "secret"
  name     = "s3/${each.key}/config"

  data_json = jsonencode({
    ENDPOINT   = each.value.endpoint
    REGION     = each.value.region
    AWS_REGION = each.value.region
    PATH_STYLE = each.value.path_style
  })
}

resource "vault_kv_secret_v2" "s3_dataset_keys" {
  for_each = local.s3_dataset_names
  mount    = "secret"
  name     = "s3/${split("/", each.key)[0]}/keys/${each.value}"
  # Write-only so ephemeral RESTIC_PASSWORD is never stored in state; bump data_json_wo_version when rotating secrets.
  data_json_wo         = local.s3_dataset_payloads[each.key]
  data_json_wo_version = 1
}

resource "vault_kv_secret_v2" "s3_instance_keys" {
  for_each  = toset(keys(local.s3_instance_payloads))
  mount     = "secret"
  name      = "s3/${split("/", each.key)[0]}/keys/${split("/", each.key)[1]}"
  data_json = local.s3_instance_payloads[each.key]
}

resource "vault_kv_secret_v2" "s3_admin_token" {
  for_each = local.garage_tiers
  mount    = "secret"
  name     = "s3/${each.key}/token/admin"

  # Write-only so ephemeral Garage admin tokens are never stored in state; bump data_json_wo_version when rotating tokens.
  data_json_wo = jsonencode({
    ADMIN_TOKEN = local.garage_tokens[each.key]
  })
  data_json_wo_version = 1
}
