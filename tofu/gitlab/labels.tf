import {
  for_each = { for k, v in local.group_labels : k => v if try(v.import, false) }

  to = gitlab_group_label.this[each.key]
  id = "${local.group_id}:${each.key}"
}

resource "gitlab_group_label" "this" {
  for_each = local.group_labels

  group       = tostring(local.group_id)
  name        = each.key
  color       = each.value.color
  description = try(each.value.description, "")
}
