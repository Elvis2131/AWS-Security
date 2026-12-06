variable "cloudtrail_log_group_name" {
  description = "CloudWatch log group that receives CloudTrail events. Metric filters are created in context.home_region."
  type        = string

  validation {
    condition     = can(regex("^[\\w./#-]{1,512}$", var.cloudtrail_log_group_name))
    error_message = "cloudtrail_log_group_name must be a valid CloudWatch log group name."
  }
}

variable "alarm_subscriptions" {
  description = "Subscribers notified when an alarm fires. The benchmark requires at least one active subscriber."
  type = list(object({
    protocol = string
    endpoint = string
  }))
  default  = []
  nullable = false

  validation {
    condition     = alltrue([for s in var.alarm_subscriptions : contains(["email", "email-json", "https", "sqs", "lambda", "sms"], s.protocol)])
    error_message = "alarm_subscriptions[*].protocol must be one of: email, email-json, https, sqs, lambda, sms."
  }

  validation {
    condition = alltrue([
      for s in var.alarm_subscriptions :
      can(regex("^[^@\\s]+@[^@\\s]+\\.[^@\\s]+$", s.endpoint)) if startswith(s.protocol, "email")
    ])
    error_message = "alarm_subscriptions with an email protocol must use a valid email address as endpoint."
  }
}

variable "existing_sns_topic_arn" {
  description = "Send alarms to this existing SNS topic instead of creating one."
  type        = string
  default     = null

  validation {
    condition     = var.existing_sns_topic_arn == null || can(regex("^arn:aws[a-z-]*:sns:[a-z0-9-]+:[0-9]{12}:.+$", var.existing_sns_topic_arn))
    error_message = "existing_sns_topic_arn must be an SNS topic ARN."
  }
}

variable "kms_key_arn" {
  description = "KMS key encrypting the SNS topic. Null uses the AWS managed key alias/aws/sns."
  type        = string
  default     = null
}

variable "metric_namespace" {
  description = "CloudWatch namespace shared by every benchmark metric."
  type        = string
  default     = "CISBenchmark"
  nullable    = false

  validation {
    condition     = can(regex("^[\\w./#:-]{1,255}$", var.metric_namespace)) && !startswith(var.metric_namespace, "AWS/")
    error_message = "metric_namespace must be a valid custom CloudWatch namespace and must not start with AWS/."
  }
}

variable "alarm_period_seconds" {
  description = "Evaluation period of each alarm in seconds."
  type        = number
  default     = 300
  nullable    = false

  validation {
    condition     = var.alarm_period_seconds >= 60 && var.alarm_period_seconds % 60 == 0
    error_message = "alarm_period_seconds must be a multiple of 60 and at least 60."
  }
}

variable "alarm_thresholds" {
  description = "Per-control alarm threshold overrides, e.g. { \"5.1\" = 5 } to tolerate noisy unauthorized-call alerts. Controls not listed alarm on the first event."
  type        = map(number)
  default     = {}
  nullable    = false

  validation {
    condition     = alltrue([for id, threshold in var.alarm_thresholds : can(regex("^5\\.([1-9]|1[0-5])$", id)) && threshold >= 1])
    error_message = "alarm_thresholds keys must be control IDs 5.1 to 5.15 and values must be at least 1."
  }
}

variable "sso_in_use" {
  description = "Use the benchmark's alternative 5.2 pattern that only matches successful IAM-user sign-ins, reducing false positives when single sign-on is used."
  type        = bool
  default     = false
  nullable    = false
}
