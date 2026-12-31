# The token is read from the GITLAB_TOKEN environment variable (an api-scoped token).
provider "gitlab" {
  base_url = var.gitlab_url
}
