variable "gateway_endpoint_services" {
  description = "AWS services reached through gateway VPC endpoints (CIS 6.8)."
  type        = list(string)
  default     = ["s3", "dynamodb"]
  nullable    = false

  validation {
    condition     = alltrue([for s in var.gateway_endpoint_services : contains(["s3", "dynamodb"], s)])
    error_message = "gateway_endpoint_services may only contain: s3, dynamodb."
  }
}
