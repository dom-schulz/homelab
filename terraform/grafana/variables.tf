variable "grafana_url" {
  type        = string
  description = "Grafana on the monitoring host, e.g. http://<host>:3000"
}

variable "grafana_auth" {
  type        = string
  sensitive   = true
  description = "Service account token (Admin role)"
}
