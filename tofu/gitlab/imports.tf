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

# ------------------------------------------------------------------------------
# Group CI/CD Variables (group_id:key:environment_scope)
# ------------------------------------------------------------------------------

import {
  to = gitlab_group_variable.bot_tokens["renovate-bot"]
  id = "4:RENOVATE_TOKEN:*"
}

import {
  to = gitlab_group_variable.openbao["ARGOCD_AUTH_TOKEN"]
  id = "4:ARGOCD_AUTH_TOKEN:*"
}

import {
  to = gitlab_group_variable.openbao["ARGOCD_URL"]
  id = "4:ARGOCD_URL:*"
}

import {
  to = gitlab_group_variable.openbao["BAO_URL"]
  id = "4:BAO_URL:*"
}

import {
  to = gitlab_group_variable.openbao["DH_TOKEN"]
  id = "4:DH_TOKEN:*"
}

import {
  to = gitlab_group_variable.openbao["DH_USERNAME"]
  id = "4:DH_USERNAME:*"
}

import {
  to = gitlab_group_variable.openbao["HF_TOKEN"]
  id = "4:HF_TOKEN:*"
}

import {
  to = gitlab_group_variable.openbao["HOST_PD05WD"]
  id = "4:HOST_PD05WD:*"
}

import {
  to = gitlab_group_variable.openbao["HOST_PS02SN"]
  id = "4:HOST_PS02SN:*"
}

import {
  to = gitlab_group_variable.openbao["HOST_PS10RP"]
  id = "4:HOST_PS10RP:*"
}

import {
  to = gitlab_group_variable.openbao["NTFY_CRED"]
  id = "4:NTFY_CRED:*"
}

import {
  to = gitlab_group_variable.openbao["NTFY_TOPIC"]
  id = "4:NTFY_TOPIC:*"
}

import {
  to = gitlab_group_variable.openbao["NTFY_URL"]
  id = "4:NTFY_URL:*"
}

import {
  to = gitlab_group_variable.openbao["RENOVATE_DHI_TOKEN"]
  id = "4:RENOVATE_DHI_TOKEN:*"
}

import {
  to = gitlab_group_variable.openbao["RENOVATE_DHI_USER"]
  id = "4:RENOVATE_DHI_USER:*"
}

import {
  to = gitlab_group_variable.openbao["RENOVATE_GITHUB_COM_TOKEN"]
  id = "4:RENOVATE_GITHUB_COM_TOKEN:*"
}

import {
  to = gitlab_group_variable.openbao["RENOVATE_REDIS_URL"]
  id = "4:RENOVATE_REDIS_URL:*"
}

import {
  to = gitlab_group_variable.openbao["SSH_PORT"]
  id = "4:SSH_PORT:*"
}

import {
  to = gitlab_group_variable.openbao["SSH_PORT_PD05WD"]
  id = "4:SSH_PORT_PD05WD:*"
}

import {
  to = gitlab_group_variable.openbao["SSH_USER"]
  id = "4:SSH_USER:*"
}
