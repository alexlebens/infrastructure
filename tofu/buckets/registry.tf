# ==============================================================================
# S3 Registry (OpenBao)
#
# Tier-letter based discovery. Consumers (apps via ESO, rclone, other tofu
# stacks) only need the tier letter:
#
#   secret/s3/<tier>/config            ENDPOINT, REGION, PATH_STYLE
#   secret/s3/<tier>/keys/<dataset>    same payload as the legacy keys path, without ENDPOINT
#   secret/s3/<tier>/keys/admin|read   same payload as the legacy keys path, without ENDPOINT
#   secret/s3/<tier>/token/admin       ADMIN_TOKEN (Garage admin API; tiers a-c, only when set)
#
# ENDPOINT lives only in config (never in key entries) and is always the common external (TLS) address so it resolves from
# every cluster and off-cluster tool.
#
# Legacy paths (<id>/garage/keys/..., cs01bb/s3/keys/...) are untouched and
# keep their current content. The new key paths are derived from the legacy
# resources, so the two can never diverge. Migrate consumers over time, then
# delete the legacy resources.
#
# TODO: Once all consumers use s3/<tier>/ and the legacy resources are removed,
# fold this file into main.tf. The new resources should then build their
# payloads directly from garage_key / b2_application_key (not via the legacy
# data_json), the s3_tiers map moves to locals.tf, and this file is deleted.
# ==============================================================================

locals {
  # Legacy dataset keys by "<tier>/<dataset>". Names (non-sensitive, used for
  # for_each) and payloads (sensitive data_json) are kept in separate maps. Only
  # name/data_json are referenced; whole resource objects would pull in the
  # deprecated `data` attribute.
  s3_legacy_dataset_names = merge(
    { for k, r in vault_kv_secret_v2.a_ps02sn_keys : "a/${k}" => basename(r.name) },
    { for k, r in vault_kv_secret_v2.b_cl01tl_keys : "b/${k}" => basename(r.name) },
    { for k, r in vault_kv_secret_v2.c_ps10rp_keys : "c/${k}" => basename(r.name) },
    { for k, r in vault_kv_secret_v2.d_cs01bb_keys : "d/${k}" => basename(r.name) },
  )

  s3_legacy_dataset_payloads = merge(
    { for k, r in vault_kv_secret_v2.a_ps02sn_keys : "a/${k}" => r.data_json },
    { for k, r in vault_kv_secret_v2.b_cl01tl_keys : "b/${k}" => r.data_json },
    { for k, r in vault_kv_secret_v2.c_ps10rp_keys : "c/${k}" => r.data_json },
    { for k, r in vault_kv_secret_v2.d_cs01bb_keys : "d/${k}" => r.data_json },
  )

  # Garage admin API tokens by tier (empty when not supplied, e.g. mock/plan runs)
  s3_admin_tokens = {
    a = var.garage_a_ps02sn_token
    b = var.garage_b_cl01tl_token
    c = var.garage_c_ps10rp_token
  }

  s3_admin_token_tiers = toset([for t, v in local.s3_admin_tokens : t if nonsensitive(v != "")])

  s3_legacy_instance_payloads = {
    "a/admin" = vault_kv_secret_v2.a_ps02sn_admin_key.data_json
    "a/read"  = vault_kv_secret_v2.a_ps02sn_read_key.data_json
    "b/admin" = vault_kv_secret_v2.b_cl01tl_admin_key.data_json
    "b/read"  = vault_kv_secret_v2.b_cl01tl_read_key.data_json
    "c/admin" = vault_kv_secret_v2.c_ps10rp_admin_key.data_json
    "c/read"  = vault_kv_secret_v2.c_ps10rp_read_key.data_json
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
  for_each = local.s3_legacy_dataset_names
  mount    = "secret"
  name     = "s3/${split("/", each.key)[0]}/keys/${each.value}"

  # ENDPOINT is intentionally excluded (legacy tier B carries one); it lives
  # only in s3/<tier>/config.
  data_json = jsonencode({
    for k, v in jsondecode(local.s3_legacy_dataset_payloads[each.key]) : k => v if k != "ENDPOINT"
  })
}

resource "vault_kv_secret_v2" "s3_instance_keys" {
  for_each = toset(keys(local.s3_legacy_instance_payloads))
  mount    = "secret"
  name     = "s3/${split("/", each.key)[0]}/keys/${split("/", each.key)[1]}"

  data_json = jsonencode({
    for k, v in jsondecode(local.s3_legacy_instance_payloads[each.key]) : k => v if k != "ENDPOINT"
  })
}

resource "vault_kv_secret_v2" "s3_admin_token" {
  for_each = local.s3_admin_token_tiers
  mount    = "secret"
  name     = "s3/${each.key}/token/admin"

  data_json = jsonencode({
    ADMIN_TOKEN = local.s3_admin_tokens[each.key]
  })
}
