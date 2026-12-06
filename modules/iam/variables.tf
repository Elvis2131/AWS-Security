variable "security_contact" {
  description = "Security alternate contact registered on the account (CIS 2.3). Use a distribution list, not a personal mailbox. Null skips the control."
  type = object({
    name  = string
    title = string
    email = string
    phone = string
  })
  default = null

  validation {
    condition     = var.security_contact == null || can(regex("^[^@\\s]+@[^@\\s]+\\.[^@\\s]+$", var.security_contact.email))
    error_message = "security_contact.email must be a valid email address."
  }

  validation {
    condition     = var.security_contact == null || can(regex("^\\+?[0-9 ()-]{7,20}$", var.security_contact.phone))
    error_message = "security_contact.phone must be a phone number, e.g. +44 20 7946 0000."
  }
}

variable "password_minimum_length" {
  description = "Minimum IAM user password length (CIS 2.8 requires 14 or more)."
  type        = number
  default     = 14
  nullable    = false

  validation {
    condition     = var.password_minimum_length >= 14 && var.password_minimum_length <= 128
    error_message = "password_minimum_length must be between 14 and 128 to satisfy CIS 2.8."
  }
}

variable "password_reuse_prevention" {
  description = "Number of previous passwords that cannot be reused (CIS 2.9 requires 24)."
  type        = number
  default     = 24
  nullable    = false

  validation {
    condition     = var.password_reuse_prevention == 24
    error_message = "password_reuse_prevention must be 24 (the maximum IAM allows) to satisfy CIS 2.9."
  }
}

variable "password_max_age_days" {
  description = "Days before an IAM user password expires. 0 disables expiry."
  type        = number
  default     = 0
  nullable    = false

  validation {
    condition     = var.password_max_age_days >= 0 && var.password_max_age_days <= 1095
    error_message = "password_max_age_days must be between 0 and 1095."
  }
}

variable "support_role_name" {
  description = "Name of the AWS Support role (CIS 2.15). Defaults to <name_prefix>-aws-support."
  type        = string
  default     = null

  validation {
    condition     = var.support_role_name == null || can(regex("^[\\w+=,.@-]{1,64}$", var.support_role_name))
    error_message = "support_role_name must be a valid IAM role name of at most 64 characters."
  }
}

variable "support_role_trusted_principals" {
  description = "IAM principal ARNs allowed to assume the support role. Defaults to the account root, which delegates the decision to IAM policies in this account."
  type        = list(string)
  default     = []
  nullable    = false

  validation {
    condition     = alltrue([for arn in var.support_role_trusted_principals : can(regex("^arn:aws[a-z-]*:(iam|sts)::[0-9]{12}:.+$", arn))])
    error_message = "support_role_trusted_principals must be IAM or STS principal ARNs."
  }
}

variable "access_analyzer_type" {
  description = "Zone of trust for the external access analyzers (CIS 2.18). ORGANIZATION requires the management or delegated administrator account."
  type        = string
  default     = "ACCOUNT"
  nullable    = false

  validation {
    condition     = contains(["ACCOUNT", "ORGANIZATION"], var.access_analyzer_type)
    error_message = "access_analyzer_type must be ACCOUNT or ORGANIZATION."
  }
}
