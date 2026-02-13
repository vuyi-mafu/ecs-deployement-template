variable "repository_name" {
  description = "Name of the ECR repository"
  type        = string
}

variable "environment" {
  description = "Environment name"
  type        = string
}

variable "image_tag_mutability" {
  description = "Image tag mutability setting (MUTABLE or IMMUTABLE)"
  type        = string
  default     = "MUTABLE"
}

variable "scan_on_push" {
  description = "Enable image scanning on push"
  type        = bool
  default     = true
}

variable "encryption_type" {
  description = "Encryption type (AES256 or KMS)"
  type        = string
  default     = "AES256"
}

variable "kms_key_arn" {
  description = "KMS key ARN for encryption (required if encryption_type is KMS)"
  type        = string
  default     = null
}

variable "image_count_limit" {
  description = "Number of images to retain"
  type        = number
  default     = 10
}

variable "untagged_days" {
  description = "Days to retain untagged images"
  type        = number
  default     = 7
}

variable "github_oidc_role_arn" {
  description = "GitHub OIDC role ARN for ECR access"
  type        = string
  default     = ""
}
