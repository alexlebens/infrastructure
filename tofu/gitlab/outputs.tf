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
