# One-time import blocks for existing GitLab bot users and homelab group memberships.
# Remove this file after the first successful `tofu-gitlab-apply`.

# ------------------------------------------------------------------------------
# Bot Users
# ------------------------------------------------------------------------------

import {
  to = gitlab_user.bots["argocd-bot"]
  id = "22"
}

import {
  to = gitlab_user.bots["kargo-bot"]
  id = "21"
}

import {
  to = gitlab_user.bots["pipedash-bot"]
  id = "23"
}

import {
  to = gitlab_user.bots["homepage-bot"]
  id = "24"
}

import {
  to = gitlab_user.bots["renovate-bot"]
  id = "15"
}

# ------------------------------------------------------------------------------
# Group Memberships (group_id:user_id)
# ------------------------------------------------------------------------------

import {
  to = gitlab_group_membership.bots["argocd-bot"]
  id = "4:22"
}

import {
  to = gitlab_group_membership.bots["kargo-bot"]
  id = "4:21"
}

import {
  to = gitlab_group_membership.bots["pipedash-bot"]
  id = "4:23"
}

import {
  to = gitlab_group_membership.bots["homepage-bot"]
  id = "4:24"
}

import {
  to = gitlab_group_membership.bots["renovate-bot"]
  id = "4:15"
}
