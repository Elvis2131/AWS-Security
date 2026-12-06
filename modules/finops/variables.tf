variable "features" {
  description = "Switch individual FinOps features on or off."
  type = object({
    budgets              = optional(bool, true)
    anomaly_detection    = optional(bool, true)
    compute_optimizer    = optional(bool, true)
    cost_allocation_tags = optional(bool, true)
  })
  default  = {}
  nullable = false
}

variable "notification_emails" {
  description = "Recipients of budget alerts and cost anomaly reports. Use a distribution list. AWS Budgets accepts at most 10."
  type        = list(string)
  default     = []
  nullable    = false

  validation {
    condition     = length(var.notification_emails) <= 10 && alltrue([for e in var.notification_emails : can(regex("^[^@\\s]+@[^@\\s]+\\.[^@\\s]+$", e))])
    error_message = "notification_emails must contain at most 10 valid email addresses."
  }

  validation {
    condition = length(var.notification_emails) > 0 || !(
      (var.features.budgets && (var.monthly_budget_usd != null || length(var.service_budgets_usd) > 0)) || var.features.anomaly_detection
    )
    error_message = "notification_emails is required when budgets or anomaly detection are deployed: an alert nobody receives is not a control."
  }
}

variable "monthly_budget_usd" {
  description = "Monthly cost budget for the whole account, in USD. Null creates no account budget."
  type        = number
  default     = null

  validation {
    condition     = var.monthly_budget_usd == null || try(var.monthly_budget_usd > 0, false)
    error_message = "monthly_budget_usd must be greater than 0."
  }
}

variable "budget_alerts" {
  description = "When to alert, as a percentage of each budget. ACTUAL compares money already spent; FORECASTED compares the projected month-end total."
  type = list(object({
    threshold_percent = number
    type              = string
  }))
  default = [
    { threshold_percent = 80, type = "ACTUAL" },
    { threshold_percent = 100, type = "ACTUAL" },
    { threshold_percent = 100, type = "FORECASTED" },
  ]
  nullable = false

  validation {
    condition     = length(var.budget_alerts) >= 1 && length(var.budget_alerts) <= 5
    error_message = "budget_alerts must contain between 1 and 5 alerts (the AWS Budgets limit per budget)."
  }

  validation {
    condition     = alltrue([for a in var.budget_alerts : contains(["ACTUAL", "FORECASTED"], a.type) && a.threshold_percent > 0 && a.threshold_percent <= 1000])
    error_message = "Each budget alert needs type ACTUAL or FORECASTED and a threshold_percent between 1 and 1000."
  }
}

variable "service_budgets_usd" {
  description = "Optional monthly budgets per AWS service, keyed by the Cost Explorer service name, e.g. { \"Amazon Bedrock\" = 500 }."
  type        = map(number)
  default     = {}
  nullable    = false

  validation {
    condition     = alltrue([for amount in values(var.service_budgets_usd) : amount > 0])
    error_message = "service_budgets_usd amounts must be greater than 0."
  }
}

variable "anomaly_threshold_usd" {
  description = "Report a cost anomaly once its total impact reaches this many USD."
  type        = number
  default     = 100
  nullable    = false

  validation {
    condition     = var.anomaly_threshold_usd >= 1
    error_message = "anomaly_threshold_usd must be at least 1."
  }
}

variable "anomaly_frequency" {
  description = "How often anomaly reports are emailed."
  type        = string
  default     = "DAILY"
  nullable    = false

  validation {
    condition     = contains(["DAILY", "WEEKLY"], var.anomaly_frequency)
    error_message = "anomaly_frequency must be DAILY or WEEKLY (IMMEDIATE needs an SNS subscriber, which this module does not create)."
  }
}

variable "cost_allocation_tag_keys" {
  description = "Tag keys to activate as cost allocation tags so spend can be grouped by them. A key must already have appeared on a billed resource, and activation must run in the management account of an organization."
  type        = list(string)
  default     = []
  nullable    = false

  validation {
    condition     = alltrue([for k in var.cost_allocation_tag_keys : length(k) >= 1 && length(k) <= 128 && !startswith(lower(k), "aws:")])
    error_message = "cost_allocation_tag_keys must be 1-128 characters and must not start with aws:."
  }
}
