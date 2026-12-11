variable "unifi_url" {
  description = "UniFi gateway (UDM-Pro) base URL, without /api"
  type        = string
  default     = "https://10.232.0.1"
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
