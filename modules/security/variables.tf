variable "config_rules_enabled" {
  description = "Deploy the AWS Config managed rules that detect non-compliance. Requires an AWS Config recorder in each region (CIS 4.3, logging module)."
  type        = bool
  default     = true
  nullable    = false
}

variable "securityhub_standards" {
  description = "Security Hub standards to subscribe to in every region, as ARN suffixes. Set a newer benchmark version here once Security Hub offers it in your regions."
  type        = list(string)
  default     = ["standards/cis-aws-foundations-benchmark/v/3.0.0"]
  nullable    = false

  validation {
    condition     = alltrue([for s in var.securityhub_standards : can(regex("^(standards|ruleset)/[a-z0-9-]+/v/[0-9.]+$", s))])
    error_message = "securityhub_standards entries must look like standards/cis-aws-foundations-benchmark/v/3.0.0."
  }
}

variable "securityhub_enable_default_standards" {
  description = "Let Security Hub subscribe to its default standards in addition to securityhub_standards."
  type        = bool
  default     = false
  nullable    = false
}

variable "max_unused_credential_days" {
  description = "Days of inactivity after which credentials are flagged (CIS 2.11 allows at most 45)."
  type        = number
  default     = 45
  nullable    = false

  validation {
    condition     = var.max_unused_credential_days >= 1 && var.max_unused_credential_days <= 45
    error_message = "max_unused_credential_days must be between 1 and 45 to satisfy CIS 2.11."
  }
}

variable "max_access_key_age_days" {
  description = "Maximum access key age before it is flagged (CIS 2.12 allows at most 90)."
  type        = number
  default     = 90
  nullable    = false

  validation {
    condition     = var.max_access_key_age_days >= 1 && var.max_access_key_age_days <= 90
    error_message = "max_access_key_age_days must be between 1 and 90 to satisfy CIS 2.12."
  }
}

variable "additional_admin_ports" {
  description = "Extra remote-administration ports that must not be open to the internet, on top of 22, 3389 (CIS 6.3/6.4) and 445 (CIS 6.1.2). At most two."
  type        = list(number)
  default     = []
  nullable    = false

  validation {
    condition     = length(var.additional_admin_ports) <= 2 && alltrue([for p in var.additional_admin_ports : p >= 1 && p <= 65535 && floor(p) == p])
    error_message = "additional_admin_ports accepts at most two whole port numbers between 1 and 65535."
  }
}
