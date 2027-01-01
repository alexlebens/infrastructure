# ==============================================================================
# GitLab Projects (group: homelab)
#
# Keys are the project paths inside the group. Fields:
#   visibility      private, internal or public
#   description     Optional project description
#   default_branch  Optional; omit for projects without commits yet
#
# To adopt an existing resource created in the GitLab UI, add it here and
# temporarily add an import block (or run `tofu import`).
#
# Shared merge request settings are applied to every project in main.tf.
# Projects are never deleted through tofu (prevent_destroy).
# ==============================================================================
locals {
  group_id = 4 # homelab

  projects = {
    "infrastructure" = {
      visibility     = "public"
      default_branch = "main"
      description    = "Monorepo for all infrastructure and tooling in my homelab."
    }
    "helm-charts" = {
      visibility     = "public"
      default_branch = "main"
      description    = "Published helm charts, mostly for deploying common services in my homelab."
    }
    "docs" = {
      visibility     = "public"
      default_branch = "main"
      description    = "Zensical based personal documentation site."
    }
    "blog" = {
      visibility     = "public"
      default_branch = "main"
      description    = "Personal blogging site built with Astro."
    }
    "ci-templates" = {
      visibility     = "internal"
      default_branch = "main"
      description    = "Shared GitLab CI/CD components."
    }
    "ci-images" = {
      visibility     = "internal"
      default_branch = "main"
      description    = "Images for GitLab to use as runners."
    }
  }

  # ==============================================================================
  # Group Labels (group: homelab)
  #
  # Keys are the label names. Fields:
  #   color        6-digit hex color (e.g. "#3498db")
  #   description  Optional label description
  # ==============================================================================
  group_labels = {
    "Archived" = {
      color       = "#7f8c8d"
      description = "Archived or superseded items"
    }
    "Automated" = {
      color       = "#b63131ff"
      description = "Automated CI updates and maintenance"
    }
    "Backlog" = {
      color       = "#bdc3c7"
      description = "Queued work not yet started"
    }
    "Deploy" = {
      color       = "#e67e22"
      description = "Deployment-related changes"
    }
    "Done" = {
      color       = "#2ecc71"
      description = "Completed work"
    }
    "In Progress" = {
      color       = "#3498db"
      description = "Work currently underway"
    }
    "In Review" = {
      color       = "#9b59b6"
      description = "Ready for or undergoing review"
    }
    "Priority" = {
      color       = "#e74c3c"
      description = "High-priority item"
    }
    "Renovate" = {
      color       = "#308be3"
      description = "Automated dependency updates from Renovate"
    }
    "automerge" = {
      color       = "#16a085"
      description = "Eligible for automatic merge when pipeline succeeds"
    }
    "chart" = {
      color       = "#0f1689"
      description = "Helm chart updates"
    }
    "dependency" = {
      color       = "#0366d6"
      description = "General dependency updates"
    }
    "docker" = {
      color       = "#2496ed"
      description = "Container image and Dockerfile updates"
    }
    "github-releases" = {
      color       = "#24292e"
      description = "GitHub release version updates"
    }
    "github-tags" = {
      color       = "#586069"
      description = "GitHub tag version updates"
    }
    "image" = {
      color       = "#1d76db"
      description = "Container image updates"
    }
    "npm" = {
      color       = "#cb3837"
      description = "Node.js / npm dependency updates"
    }
    "pypi" = {
      color       = "#3775a9"
      description = "Python / PyPI dependency updates"
    }
    "terraform-provider" = {
      color       = "#7b42bc"
      description = "OpenTofu / Terraform provider updates"
    }
    "tools" = {
      color       = "#6c757d"
      description = "CLI and mise toolchain updates"
    }
  }

  # ==============================================================================
  # Protected Branches (CE-compatible attributes only)
  #
  # Keys are "<project>/<branch>". Fields:
  #   project             Key in local.projects
  #   branch              Branch name to protect
  #   push_access_level   Optional; defaults to "maintainer"
  #   merge_access_level  Optional; defaults to "maintainer"
  #   allow_force_push    Optional; defaults to false
  # ==============================================================================
  protected_branches = {
    "infrastructure/main" = {
      project = "infrastructure"
      branch  = "main"
    }
    "infrastructure/manifests" = {
      project = "infrastructure"
      branch  = "manifests"
    }
    "helm-charts/main" = {
      project = "helm-charts"
      branch  = "main"
    }
    "docs/main" = {
      project = "docs"
      branch  = "main"
    }
    "blog/main" = {
      project = "blog"
      branch  = "main"
    }
    "ci-templates/main" = {
      project = "ci-templates"
      branch  = "main"
    }
    "ci-images/main" = {
      project = "ci-images"
      branch  = "main"
    }
  }

  # ==============================================================================
  # Project Webhooks
  #
  # Keys are descriptive names (e.g. "infrastructure-argocd"). Fields:
  #   project                    Key in local.projects
  #   url                        Webhook destination URL
  #   push_events                Optional; defaults to true
  #   push_events_branch_filter  Optional branch filter
  #   merge_requests_events      Optional; defaults to false
  #   tag_push_events            Optional; defaults to false
  #   enable_ssl_verification    Optional; defaults to true
  # ==============================================================================
  project_hooks = {}

  # ==============================================================================
  # Bot Accounts & Rotating Personal Access Tokens (group: homelab)
  #
  # Dedicated user accounts are used because service accounts require a license
  # on GitLab CE. Tokens are rotated on apply when within 14 days of their
  # 90-day expiry and written to OpenBao (KV v2 mount "secret").
  # ==============================================================================
  bots = {
    "argocd-bot" = {
      name              = "ArgoCD"
      email             = "argocd-bot@alexlebens.dev"
      access_level      = "reporter"
      scopes            = ["read_repository"]
      openbao_path      = "cl01tl/gitlab/users/argocd-bot"
      openbao_token_key = "argocd-cl01tl"
    }
    "kargo-bot" = {
      name              = "Kargo"
      email             = "kargo-bot@alexlebens.dev"
      access_level      = "maintainer"
      scopes            = ["read_repository", "write_repository"]
      openbao_path      = "cl01tl/gitlab/users/kargo-bot"
      openbao_token_key = "gitlab-infrastructure"
    }
    "pipedash-bot" = {
      name              = "Pipedash"
      email             = "pipedash-bot@alexlebens.dev"
      access_level      = "guest"
      scopes            = ["read_api"]
      openbao_path      = "cl01tl/gitlab/users/pipedash-bot"
      openbao_token_key = "pipedash-cl01tl"
    }
    "homepage-bot" = {
      name              = "Homepage"
      email             = "homepage-bot@alexlebens.dev"
      access_level      = "guest"
      scopes            = ["read_api"]
      openbao_path      = "cl01tl/gitlab/users/homepage-bot"
      openbao_token_key = "homepage-cl01tl"
      include_user_id   = true
    }
    "renovate-bot" = {
      name                  = "Renovate"
      email                 = "renovate-bot@alexlebens.dev"
      access_level          = "maintainer"
      scopes                = ["api", "read_repository", "write_repository"]
      openbao_path          = "cl01tl/gitlab/users/renovate-bot"
      openbao_token_key     = "token"
      gitlab_group_variable = "RENOVATE_TOKEN"
    }
  }

  # ==============================================================================
  # Group CI/CD Variables Synced from OpenBao (group: homelab)
  #
  # Keys are GitLab CI/CD variable names. Paths are relative to KV v2 mount
  # "secret". Private LAN hostnames, SSH ports, and SSH_USER are kept in
  # OpenBao because homelab/infrastructure is a public repository.
  # ==============================================================================
  group_variables_from_openbao = {
    "ARGOCD_AUTH_TOKEN" = {
      path   = "cl01tl/argocd/credentials/gitlab"
      key    = "token"
      masked = true
    }
    "ARGOCD_URL" = {
      path   = "cl01tl/gitlab/groups/homelab/env"
      key    = "ARGOCD_URL"
      masked = false
    }
    "BAO_URL" = {
      path   = "cl01tl/gitlab/groups/homelab/env"
      key    = "BAO_URL"
      masked = false
    }
    "DH_TOKEN" = {
      path   = "dockerhub/tokens/gitlab"
      key    = "DH_TOKEN"
      masked = true
    }
    "DH_USERNAME" = {
      path   = "dockerhub/tokens/gitlab"
      key    = "DH_USERNAME"
      masked = true
    }
    "HF_TOKEN" = {
      path   = "huggingface/token"
      key    = "gitlab-cl01tl"
      masked = true
    }
    "HOST_PD05WD" = {
      path   = "cl01tl/gitlab/groups/homelab/env"
      key    = "HOST_PD05WD"
      masked = false
    }
    "HOST_PS02SN" = {
      path   = "cl01tl/gitlab/groups/homelab/env"
      key    = "HOST_PS02SN"
      masked = false
    }
    "HOST_PS10RP" = {
      path   = "cl01tl/gitlab/groups/homelab/env"
      key    = "HOST_PS10RP"
      masked = false
    }
    "NTFY_CRED" = {
      path   = "cl01tl/ntfy/users/cl01tl"
      key    = "token"
      masked = true
    }
    "NTFY_TOPIC" = {
      path   = "cl01tl/ntfy/topics"
      key    = "gitlab"
      masked = false
    }
    "NTFY_URL" = {
      path   = "cl01tl/ntfy/config"
      key    = "internal-endpoint"
      masked = true
    }
    "RENOVATE_DHI_TOKEN" = {
      path   = "dockerhub/tokens/renovate"
      key    = "RENOVATE_DHI_TOKEN"
      masked = true
    }
    "RENOVATE_DHI_USER" = {
      path   = "dockerhub/tokens/renovate"
      key    = "RENOVATE_DHI_USER"
      masked = true
    }
    "RENOVATE_GITHUB_COM_TOKEN" = {
      path   = "github/cl01tl-gitlab-renovate"
      key    = "token"
      masked = true
    }
    "RENOVATE_REDIS_URL" = {
      path   = "cl01tl/gitlab/groups/homelab/env"
      key    = "RENOVATE_REDIS_URL"
      masked = true
    }
    "SSH_PORT" = {
      path   = "cl01tl/gitlab/groups/homelab/env"
      key    = "SSH_PORT"
      masked = false
    }
    "SSH_PORT_PD05WD" = {
      path   = "cl01tl/gitlab/groups/homelab/env"
      key    = "SSH_PORT_PD05WD"
      masked = false
    }
    "SSH_USER" = {
      path   = "cl01tl/gitlab/groups/homelab/env"
      key    = "SSH_USER"
      masked = true
    }
  }
}
