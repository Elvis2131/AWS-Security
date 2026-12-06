variable "kms_key_arns" {
  description = "Map of region => KMS key ARN encrypting the invocation log groups. Regions not listed use AWS-owned keys."
  type        = map(string)
  default     = {}
  nullable    = false
}

variable "log_retention_days" {
  description = "Retention of the model invocation log groups (CIS 7.4.2)."
  type        = number
  default     = 365
  nullable    = false

  validation {
    condition     = contains([1, 3, 5, 7, 14, 30, 60, 90, 120, 150, 180, 365, 400, 545, 731, 1096, 1827, 2192, 2557, 2922, 3288, 3653], var.log_retention_days)
    error_message = "log_retention_days must be a retention period supported by CloudWatch Logs (for example 90, 365 or 731)."
  }
}

variable "logged_modalities" {
  description = "Modalities delivered to the invocation log (CIS 7.4.2). Disable one only when the workload never uses it or its content must not be persisted."
  type = object({
    text      = optional(bool, true)
    image     = optional(bool, true)
    embedding = optional(bool, true)
    video     = optional(bool, true)
  })
  default  = {}
  nullable = false

  validation {
    condition     = anytrue(values(var.logged_modalities))
    error_message = "At least one modality must be logged; switch control 7.4.2 off to disable invocation logging entirely."
  }
}

variable "log_data_identifiers" {
  description = "CloudWatch Logs managed data identifiers masked in invocation logs (CIS 7.4.3). Keep this a superset of the guardrail PII entities."
  type        = list(string)
  default     = ["EmailAddress", "CreditCardNumber", "Ssn-US", "AwsSecretKey"]
  nullable    = false

  validation {
    condition     = length(var.log_data_identifiers) > 0 && alltrue([for id in var.log_data_identifiers : can(regex("^[A-Za-z0-9-]+$", id))])
    error_message = "log_data_identifiers must be a non-empty list of managed data identifier names such as EmailAddress."
  }
}

variable "guardrail_filter_strengths" {
  description = "Strength of each guardrail content filter (CIS 7.2.4). Every category must be present and none may be NONE."
  type        = map(string)
  default = {
    HATE          = "HIGH"
    INSULTS       = "HIGH"
    SEXUAL        = "HIGH"
    VIOLENCE      = "HIGH"
    MISCONDUCT    = "HIGH"
    PROMPT_ATTACK = "HIGH"
  }
  nullable = false

  validation {
    condition     = toset(keys(var.guardrail_filter_strengths)) == toset(["HATE", "INSULTS", "SEXUAL", "VIOLENCE", "MISCONDUCT", "PROMPT_ATTACK"])
    error_message = "guardrail_filter_strengths must define exactly: HATE, INSULTS, SEXUAL, VIOLENCE, MISCONDUCT, PROMPT_ATTACK."
  }

  validation {
    condition     = alltrue([for s in values(var.guardrail_filter_strengths) : contains(["LOW", "MEDIUM", "HIGH"], s)])
    error_message = "guardrail_filter_strengths values must be LOW, MEDIUM or HIGH. NONE leaves a category unfiltered and fails CIS 7.2.4."
  }
}

variable "guardrail_blocked_message" {
  description = "Message returned when the guardrail blocks a prompt or a response."
  type        = string
  default     = "This request was blocked by the organization's AI usage policy."
  nullable    = false

  validation {
    condition     = length(var.guardrail_blocked_message) >= 1 && length(var.guardrail_blocked_message) <= 500
    error_message = "guardrail_blocked_message must be between 1 and 500 characters."
  }
}

variable "guardrail_pii_entities" {
  description = "Map of PII entity type => action (BLOCK or ANONYMIZE) for the guardrail sensitive-information policy (CIS 7.2.5)."
  type        = map(string)
  default = {
    EMAIL                     = "ANONYMIZE"
    PHONE                     = "ANONYMIZE"
    NAME                      = "ANONYMIZE"
    US_SOCIAL_SECURITY_NUMBER = "BLOCK"
    CREDIT_DEBIT_CARD_NUMBER  = "BLOCK"
    AWS_ACCESS_KEY            = "BLOCK"
    AWS_SECRET_KEY            = "BLOCK"
  }
  nullable = false

  validation {
    condition     = length(var.guardrail_pii_entities) > 0 && alltrue([for action in values(var.guardrail_pii_entities) : contains(["BLOCK", "ANONYMIZE"], action)])
    error_message = "guardrail_pii_entities must be non-empty and every action must be BLOCK or ANONYMIZE."
  }
}

variable "guardrail_grounding_threshold" {
  description = "Minimum grounding score; responses scoring lower are blocked (CIS 7.2.6)."
  type        = number
  default     = 0.75
  nullable    = false

  validation {
    condition     = var.guardrail_grounding_threshold > 0 && var.guardrail_grounding_threshold < 1
    error_message = "guardrail_grounding_threshold must be greater than 0 and less than 1."
  }
}

variable "guardrail_relevance_threshold" {
  description = "Minimum relevance score; responses scoring lower are blocked (CIS 7.2.6)."
  type        = number
  default     = 0.75
  nullable    = false

  validation {
    condition     = var.guardrail_relevance_threshold > 0 && var.guardrail_relevance_threshold < 1
    error_message = "guardrail_relevance_threshold must be greater than 0 and less than 1."
  }
}

variable "approved_model_arns" {
  description = "Foundation model / inference profile ARN patterns that may be invoked (CIS 7.1.4). The SCP is only created when this and scp_target_ids are both set."
  type        = list(string)
  default     = []
  nullable    = false

  validation {
    condition     = alltrue([for arn in var.approved_model_arns : can(regex("^arn:aws[a-z-]*:bedrock:[a-z0-9*-]*:([0-9]{12}|\\*)?:.+$", arn))])
    error_message = "approved_model_arns must be Bedrock ARN patterns such as arn:aws:bedrock:*::foundation-model/anthropic.*."
  }
}

variable "scp_target_ids" {
  description = "Organization root, OU or account IDs the approved-model SCP is attached to (CIS 7.1.4). Requires the management account."
  type        = list(string)
  default     = []
  nullable    = false

  validation {
    condition     = alltrue([for id in var.scp_target_ids : can(regex("^(r-[0-9a-z]{4,32}|ou-[0-9a-z]{4,32}-[0-9a-z]{8,32}|[0-9]{12})$", id))])
    error_message = "scp_target_ids must be organization root (r-...), OU (ou-...) or 12-digit account IDs."
  }
}

variable "endpoint_actions" {
  description = "Map of Bedrock PrivateLink service => actions allowed through its interface endpoint (CIS 7.5.1). One endpoint is created per key in every VPC that lists subnet_ids."
  type        = map(list(string))
  default = {
    "bedrock"         = ["bedrock:Get*", "bedrock:List*"]
    "bedrock-runtime" = ["bedrock:InvokeModel", "bedrock:InvokeModelWithResponseStream", "bedrock:Converse", "bedrock:ConverseStream"]
  }
  nullable = false

  validation {
    condition = alltrue([
      for service in keys(var.endpoint_actions) :
      contains(["bedrock", "bedrock-runtime", "bedrock-agent", "bedrock-agent-runtime", "bedrock-fips", "bedrock-runtime-fips"], service)
    ])
    error_message = "endpoint_actions keys must be Bedrock PrivateLink services: bedrock, bedrock-runtime, bedrock-agent, bedrock-agent-runtime, bedrock-fips, bedrock-runtime-fips."
  }

  validation {
    condition     = alltrue(flatten([for actions in values(var.endpoint_actions) : [for a in actions : !contains(["*", "bedrock:*"], a)]]))
    error_message = "endpoint_actions must be least privilege: \"*\" and \"bedrock:*\" are not allowed (CIS 7.5.1)."
  }
}

variable "endpoint_allowed_principal_arns" {
  description = "IAM principals allowed to call Bedrock through the interface endpoints (CIS 7.5.1). Required when any VPC lists subnet_ids."
  type        = list(string)
  default     = []
  nullable    = false

  validation {
    condition     = alltrue([for arn in var.endpoint_allowed_principal_arns : can(regex("^arn:aws[a-z-]*:iam::[0-9]{12}:(role|user)/.+$", arn))])
    error_message = "endpoint_allowed_principal_arns must be IAM role or user ARNs; wildcards and account roots are not least privilege."
  }
}
