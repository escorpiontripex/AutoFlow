variable "pve_endpoint" {
  description = "URL de la API de Proxmox"
  type        = string
}

variable "pve_api_token" {
  description = "Token de API en formato usuario@realm!tokenid=secreto"
  type        = string
  sensitive   = true
}

variable "pve_node" {
  description = "Nombre del nodo de Proxmox"
  type        = string
  default     = "pve"
}

variable "ct_password" {
  description = "Contraseña de root de los contenedores creados"
  type        = string
  sensitive   = true
}

variable "ssh_public_keys" {
  description = "Claves públicas SSH que se instalan en los contenedores"
  type        = list(string)
}

variable "plan" {
  description = "Plan de despliegue: basico (solo web01) o completo (web01 y db01)"
  type        = string
  default     = "completo"

  validation {
    condition     = contains(["basico", "completo"], var.plan)
    error_message = "El plan debe ser 'basico' o 'completo'."
  }
}
