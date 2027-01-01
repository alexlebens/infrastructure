output "projects" {
  description = "Managed GitLab projects"
  value = {
    for k, v in gitlab_project.this : k => {
      id       = v.id
      web_url  = v.web_url
      ssh_url  = v.ssh_url_to_repo
      http_url = v.http_url_to_repo
    }
  }
}

output "group_labels" {
  description = "Managed GitLab group labels"
  value = {
    for k, v in gitlab_group_label.this : k => v.id
  }
}

output "protected_branches" {
  description = "Managed GitLab protected branches"
  value = {
    for k, v in gitlab_branch_protection.this : k => v.branch_protection_id
  }
}

output "bots" {
  description = "Managed GitLab bot accounts and token metadata (tokens stored in OpenBao)"
  value = {
    for k, v in gitlab_user.bots : k => {
      user_id          = v.id
      access_level     = gitlab_group_membership.bots[k].access_level
      token_expires_at = gitlab_personal_access_token.bots[k].expires_at
      openbao_path     = local.bots[k].openbao_path
    }
  }
}

output "group_variables" {
  description = "Managed GitLab group CI/CD variable names"
  value = sort(concat(
    keys(gitlab_group_variable.openbao),
    [for v in gitlab_group_variable.bot_tokens : v.key],
  ))
}
