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
