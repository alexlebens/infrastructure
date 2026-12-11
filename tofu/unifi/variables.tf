variable "unifi_url" {
  description = "UniFi gateway (UDM-Pro) base URL, without /api"
  type        = string
  default     = "https://nw01un.alexlebens.dev"
}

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
