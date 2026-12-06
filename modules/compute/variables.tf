variable "imds_hop_limit" {
  description = "Default PUT response hop limit for the instance metadata service. Use 2 for container workloads that reach IMDS through a bridge network."
  type        = number
  default     = 1
  nullable    = false

  validation {
    condition     = var.imds_hop_limit >= 1 && var.imds_hop_limit <= 64 && floor(var.imds_hop_limit) == var.imds_hop_limit
    error_message = "imds_hop_limit must be a whole number between 1 and 64."
  }
}

variable "ebs_default_kms_key_arns" {
  description = "Optional map of region => KMS key ARN used as the default EBS encryption key. Regions not listed use the AWS managed key aws/ebs."
  type        = map(string)
  default     = {}
  nullable    = false

  validation {
    condition     = alltrue([for arn in values(var.ebs_default_kms_key_arns) : can(regex("^arn:aws[a-z-]*:kms:[a-z0-9-]+:[0-9]{12}:key/.+$", arn))])
    error_message = "ebs_default_kms_key_arns values must be KMS key ARNs."
  }
}
