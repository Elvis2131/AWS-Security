variable "macie_finding_publishing_frequency" {
  description = "How often Amazon Macie publishes updated findings (CIS 3.1.3)."
  type        = string
  default     = "SIX_HOURS"
  nullable    = false

  validation {
    condition     = contains(["FIFTEEN_MINUTES", "ONE_HOUR", "SIX_HOURS"], var.macie_finding_publishing_frequency)
    error_message = "macie_finding_publishing_frequency must be FIFTEEN_MINUTES, ONE_HOUR or SIX_HOURS."
  }
}

variable "buckets" {
  description = <<-EOT
    Optional CIS-compliant buckets to create, keyed by a short name. The final
    bucket name is <name_prefix>-<key>-<account_id>-<region>.

    - region:          bucket region (defaults to context.home_region).
    - versioning:      enable object versioning.
    - expiration_days: expire current objects after N days (0 = never).
  EOT

  type = map(object({
    region          = optional(string)
    versioning      = optional(bool, true)
    expiration_days = optional(number, 0)
  }))
  default  = {}
  nullable = false

  validation {
    condition     = alltrue([for k in keys(var.buckets) : can(regex("^[a-z0-9][a-z0-9-]{0,19}$", k))])
    error_message = "buckets keys must be 1-20 characters of lowercase letters, digits and hyphens."
  }
}

variable "kms_key_arns" {
  description = "Map of region => KMS key ARN used for bucket default encryption (CIS 3.1.5). Regions not listed use SSE-S3."
  type        = map(string)
  default     = {}
  nullable    = false
}

variable "access_log_bucket" {
  description = "Bucket receiving server access logs for the buckets created here. Null disables access logging."
  type        = string
  default     = null
}
