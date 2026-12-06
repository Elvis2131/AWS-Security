variable "log_retention_days" {
  description = "Retention of the CloudWatch log groups created by this module (CloudTrail, VPC flow logs)."
  type        = number
  default     = 365
  nullable    = false

  validation {
    condition     = contains([1, 3, 5, 7, 14, 30, 60, 90, 120, 150, 180, 365, 400, 545, 731, 1096, 1827, 2192, 2557, 2922, 3288, 3653], var.log_retention_days)
    error_message = "log_retention_days must be a retention period supported by CloudWatch Logs (for example 90, 365 or 731)."
  }
}

variable "s3_log_expiration_days" {
  description = "Days after which log objects in the audit buckets expire. 0 keeps them forever."
  type        = number
  default     = 0
  nullable    = false

  validation {
    condition     = var.s3_log_expiration_days == 0 || var.s3_log_expiration_days >= 90
    error_message = "s3_log_expiration_days must be 0 (never) or at least 90 days."
  }
}

variable "s3_log_transition_days" {
  description = "Days after which log objects in the audit buckets move to s3_log_transition_storage_class. 0 keeps them in S3 Standard."
  type        = number
  default     = 0
  nullable    = false

  validation {
    condition     = var.s3_log_transition_days == 0 || var.s3_log_transition_days >= 30
    error_message = "s3_log_transition_days must be 0 (never) or at least 30 days."
  }
}

variable "s3_log_transition_storage_class" {
  description = "Storage class for archived audit logs. GLACIER_IR keeps them instantly readable for investigations."
  type        = string
  default     = "GLACIER_IR"
  nullable    = false
}

variable "force_destroy_buckets" {
  description = "Allow Terraform to delete audit buckets that still contain logs. Only for disposable test environments."
  type        = bool
  default     = false
  nullable    = false
}

variable "is_organization_trail" {
  description = "Create the trail as an organization trail. Requires the management or CloudTrail delegated administrator account."
  type        = bool
  default     = false
  nullable    = false
}

variable "s3_data_event_bucket_arns" {
  description = "Bucket ARNs whose object-level events are recorded (CIS 4.8/4.9). Empty records every bucket in the account."
  type        = list(string)
  default     = []
  nullable    = false

  validation {
    condition     = alltrue([for arn in var.s3_data_event_bucket_arns : can(regex("^arn:aws[a-z-]*:s3:::[a-z0-9][a-z0-9.-]{1,61}[a-z0-9]$", arn))])
    error_message = "s3_data_event_bucket_arns must be S3 bucket ARNs such as arn:aws:s3:::my-bucket."
  }
}

variable "bedrock_data_event_resource_types" {
  description = "Bedrock CloudTrail data-event resource types to record (CIS 7.4.1), e.g. AWS::Bedrock::KnowledgeBase. CloudTrail rejects types it does not recognise."
  type        = list(string)
  default     = ["AWS::Bedrock::AgentAlias", "AWS::Bedrock::FlowAlias", "AWS::Bedrock::KnowledgeBase"]
  nullable    = false

  validation {
    condition     = alltrue([for t in var.bedrock_data_event_resource_types : can(regex("^AWS::Bedrock[A-Za-z]*::[A-Za-z]+$", t))])
    error_message = "bedrock_data_event_resource_types must be CloudTrail resource types in the AWS::Bedrock namespace."
  }
}

variable "config_snapshot_frequency" {
  description = "How often AWS Config delivers configuration snapshots (CIS 4.3)."
  type        = string
  default     = "Twelve_Hours"
  nullable    = false

  validation {
    condition     = contains(["One_Hour", "Three_Hours", "Six_Hours", "Twelve_Hours", "TwentyFour_Hours"], var.config_snapshot_frequency)
    error_message = "config_snapshot_frequency must be One_Hour, Three_Hours, Six_Hours, Twelve_Hours or TwentyFour_Hours."
  }
}

variable "flow_log_traffic_type" {
  description = "Traffic captured by VPC flow logs (CIS 4.7). The benchmark requires rejected traffic at minimum."
  type        = string
  default     = "REJECT"
  nullable    = false

  validation {
    condition     = contains(["REJECT", "ALL"], var.flow_log_traffic_type)
    error_message = "flow_log_traffic_type must be REJECT or ALL (ACCEPT alone does not satisfy CIS 4.7)."
  }
}
