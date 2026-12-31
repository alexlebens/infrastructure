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
}
