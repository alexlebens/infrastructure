# ==============================================================================
# GitLab Projects (group: homelab)
#
# Keys are the project paths inside the group. Fields:
#   id           Existing project ID, used to import the project into state
#   visibility   private, internal or public
#   description  Optional project description
#   default_branch  Optional; omit for projects without commits yet
#
# Shared merge request settings are applied to every project in main.tf.
# Projects are never deleted through tofu (prevent_destroy).
# ==============================================================================
locals {
  group_id = 4 # homelab

  projects = {
    "infrastructure" = {
      id             = 44
      visibility     = "public"
      default_branch = "main"
      description    = "Monorepo for all infrastructure and tooling in my homelab."
    }
    "helm-charts" = {
      id             = 26
      visibility     = "public"
      default_branch = "main"
      description    = "Published helm charts, mostly for deploying common services in my homelab."
    }
    "docs" = {
      id             = 21
      visibility     = "public"
      default_branch = "main"
      description    = "Zensical based personal documentation site."
    }
    "blog" = {
      id             = 11
      visibility     = "public"
      default_branch = "main"
      description    = "Personal blogging site built with Astro."
    }
    "ci-templates" = {
      id             = 45
      visibility     = "internal"
      default_branch = "main"
      description    = "Shared GitLab CI/CD components."
    }
    "ci-images" = {
      id             = 46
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
  #   import_id    Optional existing numeric label ID to import into state
  # ==============================================================================
  group_labels = {
    "Archived" = {
      color       = "#7f8c8d"
      description = "Archived or superseded items"
      import_id   = 40
    }
    "Automated" = {
      color       = "#1f78d1"
      description = "Automated CI updates and maintenance"
      import_id   = 54
    }
    "Backlog" = {
      color       = "#bdc3c7"
      description = "Queued work not yet started"
      import_id   = 44
    }
    "Deploy" = {
      color       = "#e67e22"
      description = "Deployment-related changes"
      import_id   = 53
    }
    "Done" = {
      color       = "#2ecc71"
      description = "Completed work"
      import_id   = 41
    }
    "In Progress" = {
      color       = "#3498db"
      description = "Work currently underway"
      import_id   = 42
    }
    "In Review" = {
      color       = "#9b59b6"
      description = "Ready for or undergoing review"
      import_id   = 43
    }
    "Priority" = {
      color       = "#e74c3c"
      description = "High-priority item"
      import_id   = 45
    }
    "Renovate" = {
      color       = "#00b140"
      description = "Automated dependency updates from Renovate"
      import_id   = 35
    }
    "automerge" = {
      color       = "#16a085"
      description = "Eligible for automatic merge when pipeline succeeds"
      import_id   = 36
    }
    "chart" = {
      color       = "#0f1689"
      description = "Helm chart updates"
      import_id   = 46
    }
    "dependency" = {
      color       = "#0366d6"
      description = "General dependency updates"
      import_id   = 37
    }
    "docker" = {
      color       = "#2496ed"
      description = "Container image and Dockerfile updates"
      import_id   = 38
    }
    "github-releases" = {
      color       = "#24292e"
      description = "GitHub release version updates"
      import_id   = 49
    }
    "github-tags" = {
      color       = "#586069"
      description = "GitHub tag version updates"
      import_id   = 50
    }
    "image" = {
      color       = "#1d76db"
      description = "Container image updates"
      import_id   = 47
    }
    "npm" = {
      color       = "#cb3837"
      description = "Node.js / npm dependency updates"
      import_id   = 39
    }
    "pypi" = {
      color       = "#3775a9"
      description = "Python / PyPI dependency updates"
      import_id   = 51
    }
    "terraform-provider" = {
      color       = "#7b42bc"
      description = "OpenTofu / Terraform provider updates"
      import_id   = 52
    }
    "tools" = {
      color       = "#6c757d"
      description = "CLI and mise toolchain updates"
      import_id   = 48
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
  #   import              Set true to import an existing protection into state
  # ==============================================================================
  protected_branches = {
    "infrastructure/main" = {
      project = "infrastructure"
      branch  = "main"
      import  = true
    }
    "infrastructure/manifests" = {
      project = "infrastructure"
      branch  = "manifests"
      import  = true
    }
    "helm-charts/main" = {
      project = "helm-charts"
      branch  = "main"
      import  = true
    }
    "docs/main" = {
      project = "docs"
      branch  = "main"
      import  = true
    }
    "blog/main" = {
      project = "blog"
      branch  = "main"
      import  = true
    }
    "ci-templates/main" = {
      project = "ci-templates"
      branch  = "main"
      import  = true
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
  #   import_id                  Optional existing hook ID to import into state
  # ==============================================================================
  project_hooks = {}
}
