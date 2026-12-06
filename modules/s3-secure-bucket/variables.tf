variable "bucket_name" {
  description = "Globally unique bucket name."
  type        = string

  validation {
    condition     = can(regex("^[a-z0-9][a-z0-9.-]{1,61}[a-z0-9]$", var.bucket_name))
    error_message = "bucket_name must be 3-63 characters of lowercase letters, digits, dots and hyphens."
  }
}

variable "region" {
  description = "Region in which the bucket is created."
  type        = string
}

variable "partition" {
  description = "AWS partition of the bucket ARN."
  type        = string
  default     = "aws"
  nullable    = false

  validation {
    condition     = contains(["aws", "aws-cn", "aws-us-gov"], var.partition)
    error_message = "partition must be one of: aws, aws-cn, aws-us-gov."
  }
}

variable "kms_key_arn" {
  description = "KMS key for SSE-KMS default encryption. When null the bucket uses SSE-S3 (AES256). (CIS 3.1.5)"
  type        = string
  default     = null
}

variable "enforce_tls" {
  description = "Deny every request that is not sent over TLS. (CIS 3.1.1)"
  type        = bool
  default     = true
  nullable    = false
}

variable "minimum_tls_version" {
  description = "Minimum TLS version accepted by the bucket policy."
  type        = string
  default     = "1.2"
  nullable    = false

  validation {
    condition     = contains(["1.2", "1.3"], var.minimum_tls_version)
    error_message = "minimum_tls_version must be \"1.2\" or \"1.3\"."
  }
}

variable "block_public_access" {
  description = "Enable all four bucket-level Block Public Access settings. (CIS 3.1.4)"
  type        = bool
  default     = true
  nullable    = false
}

variable "versioning_enabled" {
  description = "Enable object versioning."
  type        = bool
  default     = true
  nullable    = false
}

variable "access_log_bucket" {
  description = "Name of the bucket that receives server access logs. Null disables access logging. (CIS 4.4)"
  type        = string
  default     = null
}

variable "policy_statements" {
  description = "Additional IAM policy statements (list of JSON-style statement objects) appended to the bucket policy."
  type        = any
  default     = []
  nullable    = false
}

variable "expiration_days" {
  description = "Days after which current object versions expire. 0 keeps objects forever."
  type        = number
  default     = 0
  nullable    = false

  validation {
    condition     = var.expiration_days >= 0 && floor(var.expiration_days) == var.expiration_days
    error_message = "expiration_days must be a whole number greater than or equal to 0."
  }
}

variable "transition_days" {
  description = "Days after which objects move to transition_storage_class. 0 keeps them in S3 Standard. Lowers the cost of long-lived logs."
  type        = number
  default     = 0
  nullable    = false

  validation {
    condition     = var.transition_days == 0 || (var.transition_days >= 30 && floor(var.transition_days) == var.transition_days)
    error_message = "transition_days must be 0 (never) or a whole number of at least 30 days."
  }

  validation {
    condition     = var.transition_days == 0 || var.expiration_days == 0 || var.expiration_days > var.transition_days
    error_message = "expiration_days must be greater than transition_days, otherwise objects expire before they are transitioned."
  }
}

variable "transition_storage_class" {
  description = "Storage class objects move to after transition_days."
  type        = string
  default     = "GLACIER_IR"
  nullable    = false

  validation {
    condition     = contains(["STANDARD_IA", "ONEZONE_IA", "INTELLIGENT_TIERING", "GLACIER_IR", "GLACIER", "DEEP_ARCHIVE"], var.transition_storage_class)
    error_message = "transition_storage_class must be one of: STANDARD_IA, ONEZONE_IA, INTELLIGENT_TIERING, GLACIER_IR, GLACIER, DEEP_ARCHIVE."
  }
}

variable "noncurrent_version_expiration_days" {
  description = "Days after which noncurrent object versions expire. 0 keeps them forever."
  type        = number
  default     = 90
  nullable    = false

  validation {
    condition     = var.noncurrent_version_expiration_days >= 0 && floor(var.noncurrent_version_expiration_days) == var.noncurrent_version_expiration_days
    error_message = "noncurrent_version_expiration_days must be a whole number greater than or equal to 0."
  }
}

variable "force_destroy" {
  description = "Allow Terraform to delete the bucket even when it still contains objects. Keep false outside of test environments."
  type        = bool
  default     = false
  nullable    = false
}

variable "tags" {
  description = "Tags applied to the bucket."
  type        = map(string)
  default     = {}
  nullable    = false
}
