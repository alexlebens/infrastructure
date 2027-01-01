variable "gitlab_url" {
  description = "GitLab external URL"
  type        = string
  default     = "https://gitlab.alexlebens.dev/"
}

# ==============================================================================
# OpenBao / Vault
# ==============================================================================

variable "openbao_address" {
  description = "OpenBao address"
  type        = string
  default     = ""
}

variable "openbao_token" {
  description = "Token to authenticate with OpenBao"
  type        = string
  sensitive   = true
  default     = ""
}
