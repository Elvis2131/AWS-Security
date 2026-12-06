variable "centralized_root_features" {
  description = "Centralized root access features to enable (CIS 2.1.1)."
  type        = list(string)
  default     = ["RootCredentialsManagement", "RootSessions"]
  nullable    = false

  validation {
    condition     = length(var.centralized_root_features) > 0 && alltrue([for f in var.centralized_root_features : contains(["RootCredentialsManagement", "RootSessions"], f)])
    error_message = "centralized_root_features must be a non-empty subset of: RootCredentialsManagement, RootSessions."
  }
}

variable "guardrail_target_ids" {
  description = "Organization root, OU or account IDs the baseline guardrail SCP is attached to (CIS 2.1.2). Test on a staging OU before attaching to the root."
  type        = list(string)
  default     = []
  nullable    = false

  validation {
    condition     = alltrue([for id in var.guardrail_target_ids : can(regex("^(r-[0-9a-z]{4,32}|ou-[0-9a-z]{4,32}-[0-9a-z]{8,32}|[0-9]{12})$", id))])
    error_message = "guardrail_target_ids must be organization root (r-...), OU (ou-...) or 12-digit account IDs."
  }
}

variable "guardrail_exempt_principal_arns" {
  description = "IAM principal ARN patterns exempt from the guardrail SCP, e.g. the pipeline role that manages the security baseline."
  type        = list(string)
  default     = []
  nullable    = false

  validation {
    condition     = alltrue([for arn in var.guardrail_exempt_principal_arns : can(regex("^arn:aws[a-z-]*:iam::(\\*|[0-9]{12}):.+$", arn))])
    error_message = "guardrail_exempt_principal_arns must be IAM ARN patterns such as arn:aws:iam::*:role/platform-admin."
  }
}

variable "guardrail_allowed_regions" {
  description = "When non-empty, the guardrail SCP denies regional API calls outside these regions. Global services are always exempt."
  type        = list(string)
  default     = []
  nullable    = false

  validation {
    condition     = alltrue([for r in var.guardrail_allowed_regions : can(regex("^[a-z]{2}(-[a-z]+)+-[0-9]$", r))])
    error_message = "guardrail_allowed_regions must contain valid AWS region names."
  }
}

variable "guardrail_deny_root_user" {
  description = "Deny all actions by member-account root users in the guardrail SCP (supports CIS 2.7)."
  type        = bool
  default     = true
  nullable    = false
}

variable "delegated_administrators" {
  description = "Map of AWS service principal => member account ID registered as its delegated administrator (CIS 2.1.6), e.g. { \"cloudtrail.amazonaws.com\" = \"111122223333\" }."
  type        = map(string)
  default     = {}
  nullable    = false

  validation {
    condition = alltrue([
      for service, account in var.delegated_administrators :
      can(regex("^[a-z0-9.-]+\\.amazonaws\\.com$", service)) && can(regex("^[0-9]{12}$", account))
    ])
    error_message = "delegated_administrators must map service principals (*.amazonaws.com) to 12-digit account IDs."
  }
}
