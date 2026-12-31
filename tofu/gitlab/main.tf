# ------------------------------------------------------------------------------
# Projects
# ------------------------------------------------------------------------------

import {
  for_each = local.projects

  to = gitlab_project.this[each.key]
  id = each.value.id
}

resource "gitlab_project" "this" {
  for_each = local.projects

  name         = each.key
  path         = each.key
  namespace_id = local.group_id

  visibility_level = each.value.visibility
  description      = try(each.value.description, null)
  default_branch   = try(each.value.default_branch, null)

  # Merge request workflow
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

import {
  for_each = { for k, v in local.group_labels : k => v if try(v.import_id, null) != null }

  to = gitlab_group_label.this[each.key]
  id = "${local.group_id}:${each.value.import_id}"
}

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

import {
  for_each = { for k, v in local.protected_branches : k => v if try(v.import, false) }

  to = gitlab_branch_protection.this[each.key]
  id = "${local.projects[each.value.project].id}:${each.value.branch}"
}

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

import {
  for_each = { for k, v in local.project_hooks : k => v if try(v.import_id, null) != null }

  to = gitlab_project_hook.this[each.key]
  id = "${local.projects[each.value.project].id}:${each.value.import_id}"
}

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
