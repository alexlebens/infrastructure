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
