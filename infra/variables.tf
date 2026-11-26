variable "subscription_id" {
  description = "Target Azure subscription ID (set via TF_VAR_subscription_id)."
  type        = string
}

variable "project" {
  description = "Short lowercase project name used in resource names (max 8 chars, a-z0-9)."
  type        = string
  default     = "myapp"

  validation {
    condition     = can(regex("^[a-z0-9]{2,8}$", var.project))
    error_message = "project must be 2-8 chars, lowercase letters and digits only."
  }
}

variable "environment" {
  description = "Environment name."
  type        = string

  validation {
    condition     = contains(["dev", "staging", "prod"], var.environment)
    error_message = "environment must be dev, staging or prod."
  }
}

variable "location" {
  type    = string
  default = "centralindia"
}

variable "kubernetes_version" {
  description = "AKS version. null = AKS default (current GA). Pin it in prod."
  type        = string
  default     = null
}

variable "zones" {
  description = "Availability zones for node pools (must be supported in the region)."
  type        = list(string)
  default     = ["1", "2", "3"]
}

variable "system_node_vm_size" {
  type    = string
  default = "Standard_D2s_v5"
}

variable "system_node_min" {
  type    = number
  default = 2
}

variable "system_node_max" {
  type    = number
  default = 3
}

variable "user_node_vm_size" {
  type    = string
  default = "Standard_D4s_v5"
}

variable "user_node_min" {
  type    = number
  default = 1
}

variable "user_node_max" {
  type    = number
  default = 5
}

variable "acr_sku" {
  description = "Basic, Standard or Premium. Premium enables retention of untagged manifests, geo-replication and private link."
  type        = string
  default     = "Standard"
}

variable "admin_group_object_ids" {
  description = "Entra ID group object IDs that get AKS RBAC Cluster Admin and Key Vault Secrets Officer."
  type        = list(string)
  default     = []
}

variable "api_server_authorized_ip_ranges" {
  description = "CIDRs allowed to reach the AKS API server. Empty = open (GitHub-hosted runners have no fixed IPs; use a private cluster + self-hosted runners for strict prod)."
  type        = list(string)
  default     = []
}

variable "enable_defender" {
  description = "Enable Microsoft Defender for Containers on the cluster (extra cost)."
  type        = bool
  default     = false
}

variable "log_retention_days" {
  type    = number
  default = 30
}

variable "key_vault_secret_names" {
  description = "Placeholder secrets to create in Key Vault. Real values are set out-of-band and never stored in Terraform state."
  type        = list(string)
  default     = ["app-db-password"]
}

variable "app_namespace" {
  description = "Kubernetes namespace of the app (must match the Helm deploy)."
  type        = string
  default     = "myapp"
}

variable "app_service_account" {
  description = "Kubernetes ServiceAccount used by the app (must match the Helm chart)."
  type        = string
  default     = "myapp"
}

variable "github_org" {
  description = "GitHub org/user that owns the repo (set via TF_VAR_github_org)."
  type        = string
}

variable "github_repo" {
  description = "GitHub repository name (set via TF_VAR_github_repo)."
  type        = string
}

variable "promote_from_environment" {
  description = "If set (e.g. \"dev\"), this environment's deploy identity may import images from that environment's ACR (image promotion dev -> prod). Same subscription only."
  type        = string
  default     = null
}

variable "tags" {
  type    = map(string)
  default = {}
}
