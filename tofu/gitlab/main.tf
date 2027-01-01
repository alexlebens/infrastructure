# ------------------------------------------------------------------------------
# Projects
# ------------------------------------------------------------------------------

resource "gitlab_project" "this" {
  for_each = local.projects

  name         = each.key
  path         = each.key
  namespace_id = local.group_id

  visibility_level = each.value.visibility
  description      = try(each.value.description, null)
  default_branch   = try(each.value.default_branch, null)

  # Merge request workflow
  merge_method                                     = "rebase_merge"
  squash_option                                    = "default_on"
  only_allow_merge_if_pipeline_succeeds            = true
  remove_source_branch_after_merge                 = true
  allow_merge_on_skipped_pipeline                  = false
  only_allow_merge_if_all_discussions_are_resolved = false

  lifecycle {
    # Never delete a project through tofu.
    prevent_destroy = true
  }
}

# ------------------------------------------------------------------------------
# Group Labels
# ------------------------------------------------------------------------------

resource "gitlab_group_label" "this" {
  for_each = local.group_labels

  group       = tostring(local.group_id)
  name        = each.key
  color       = each.value.color
  description = try(each.value.description, "")
}

# ------------------------------------------------------------------------------
# Protected Branches
# ------------------------------------------------------------------------------

resource "gitlab_branch_protection" "this" {
  for_each = local.protected_branches

  project            = gitlab_project.this[each.value.project].id
  branch             = each.value.branch
  push_access_level  = try(each.value.push_access_level, "maintainer")
  merge_access_level = try(each.value.merge_access_level, "maintainer")
  allow_force_push   = try(each.value.allow_force_push, false)
}

# ------------------------------------------------------------------------------
# Project Webhooks
# ------------------------------------------------------------------------------

resource "gitlab_project_hook" "this" {
  for_each = local.project_hooks

  project                   = gitlab_project.this[each.value.project].id
  url                       = each.value.url
  push_events               = try(each.value.push_events, true)
  push_events_branch_filter = try(each.value.push_events_branch_filter, null)
  merge_requests_events     = try(each.value.merge_requests_events, false)
  tag_push_events           = try(each.value.tag_push_events, false)
  enable_ssl_verification   = try(each.value.enable_ssl_verification, true)
}

# ------------------------------------------------------------------------------
# Bot Accounts, Group Memberships, Rotating PATs & OpenBao Sync
# ------------------------------------------------------------------------------

resource "random_password" "bots" {
  for_each = local.bots

  length  = 32
  special = true
}

resource "gitlab_user" "bots" {
  for_each = local.bots

  username          = each.key
  name              = each.value.name
  email             = each.value.email
  password          = random_password.bots[each.key].result
  can_create_group  = false
  projects_limit    = 0
  skip_confirmation = true
  reset_password    = false

  lifecycle {
    prevent_destroy = true
    ignore_changes  = [password, reset_password, skip_confirmation]
  }
}

resource "gitlab_group_membership" "bots" {
  for_each = local.bots

  group_id     = local.group_id
  user_id      = gitlab_user.bots[each.key].id
  access_level = each.value.access_level
}

resource "gitlab_personal_access_token" "bots" {
  for_each = local.bots

  user_id = gitlab_user.bots[each.key].id
  name    = "tofu-managed"
  scopes  = each.value.scopes

  rotation_configuration = {
    expiration_days    = 90
    rotate_before_days = 14
  }
}

resource "vault_kv_secret_v2" "bot_tokens" {
  for_each = local.bots

  mount = "secret"
  name  = each.value.openbao_path
  data_json = jsonencode(merge(
    { (each.value.openbao_token_key) = gitlab_personal_access_token.bots[each.key].token },
    try(each.value.include_user_id, false) ? { "user-id" = tostring(gitlab_user.bots[each.key].id) } : {},
  ))
}

# ------------------------------------------------------------------------------
# Group CI/CD Variables (OpenBao & Bot PATs)
# ------------------------------------------------------------------------------

data "vault_kv_secret_v2" "group_vars" {
  for_each = toset([for v in values(local.group_variables_from_openbao) : v.path])

  mount = "secret"
  name  = each.key
}

resource "gitlab_group_variable" "openbao" {
  for_each = local.group_variables_from_openbao

  group     = tostring(local.group_id)
  key       = each.key
  value     = data.vault_kv_secret_v2.group_vars[each.value.path].data[each.value.key]
  masked    = try(each.value.masked, false)
  protected = false
  raw       = true
}

resource "gitlab_group_variable" "bot_tokens" {
  for_each = { for k, v in local.bots : k => v if try(v.gitlab_group_variable, null) != null }

  group     = tostring(local.group_id)
  key       = each.value.gitlab_group_variable
  value     = gitlab_personal_access_token.bots[each.key].token
  masked    = true
  protected = false
  raw       = true
}
