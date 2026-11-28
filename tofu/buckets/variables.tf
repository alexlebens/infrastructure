# ==============================================================================
# Gitea
# ==============================================================================

variable "gitea_token" {
  description = "Gitea token for state locking and HTTP backend authentication"
  type        = string
  sensitive   = true
  default     = ""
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
