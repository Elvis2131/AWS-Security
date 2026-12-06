# GENERATED COPY of modules/_shared/vpcs.tf. Edit that file, then run `make sync`.

# Shared definition of the VPC inventory. Copied into every module that
# applies per-VPC controls (logging, networking, machine_learning).

variable "vpcs" {
  description = <<-EOT
    VPCs that receive per-VPC controls, keyed by a short stable name.

    - vpc_id:          VPC ID.
    - region:          region of the VPC (must be one of context.regions).
    - cidr_blocks:     CIDRs allowed to reach interface endpoints (CIS 7.5.1).
    - subnet_ids:      private subnets for interface endpoints (CIS 7.5.1).
    - route_table_ids: route tables associated with gateway endpoints (CIS 6.8).
  EOT

  type = map(object({
    vpc_id          = string
    region          = string
    cidr_blocks     = optional(list(string), [])
    subnet_ids      = optional(list(string), [])
    route_table_ids = optional(list(string), [])
  }))
  default  = {}
  nullable = false

  validation {
    condition     = alltrue([for k in keys(var.vpcs) : can(regex("^[a-z0-9][a-z0-9-]{0,31}$", k))])
    error_message = "vpcs keys must be 1-32 characters of lowercase letters, digits and hyphens."
  }

  validation {
    condition     = alltrue([for v in values(var.vpcs) : contains(var.context.regions, v.region)])
    error_message = "Every vpcs[*].region must be one of context.regions."
  }

  validation {
    condition     = alltrue(flatten([for v in values(var.vpcs) : [for c in v.cidr_blocks : can(cidrhost(c, 0))]]))
    error_message = "Every vpcs[*].cidr_blocks entry must be a valid CIDR block."
  }
}
