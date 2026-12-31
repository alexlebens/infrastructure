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
