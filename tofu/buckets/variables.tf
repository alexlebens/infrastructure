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
