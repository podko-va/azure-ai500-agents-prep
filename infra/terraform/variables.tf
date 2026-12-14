variable "location" {
  type    = string
  default = "eastus2"
}

variable "prefix" {
  type    = string
  default = "agentlab"
}

variable "env" {
  type    = string
  default = "dev"
}

variable "chat_model" {
  type    = object({ name = string, version = string, capacity = number })
  default = { name = "gpt-5-mini", version = "2025-08-07", capacity = 50 }
}

variable "embed_model" {
  type    = object({ name = string, version = string, capacity = number })
  default = { name = "text-embedding-3-small", version = "1", capacity = 100 }
}

variable "developer_group_object_id" {
  type        = string
  default     = ""
  description = "Entra group that gets Foundry User + search data roles. Empty = only the person who runs terraform."
}
