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
