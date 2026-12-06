# -----------------------------------------------------------------------------
# Shared module context.
#
# This file lives once in modules/_shared and is symlinked into every service
# module, so the variable, its validation rules and the control-toggle logic
# are defined in exactly one place.
# -----------------------------------------------------------------------------

variable "context" {
  description = <<-EOT
    Deployment context shared by every module.

    - name_prefix: prefix for every resource name.
    - account_id:  12-digit ID of the account being hardened.
    - partition:   AWS partition (aws, aws-cn, aws-us-gov).
    - home_region: region that hosts global/singleton resources (trail, buckets, SNS topic).
    - regions:     every region in which regional controls are applied.
    - controls:    map of CIS control ID => enabled. A control that is absent from the map is enabled.
    - tags:        tags applied to every taggable resource.
  EOT

  type = object({
    name_prefix = optional(string, "cis")
    account_id  = string
    partition   = optional(string, "aws")
    home_region = string
    regions     = list(string)
    controls    = optional(map(bool), {})
    tags        = optional(map(string), {})
  })

  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{1,19}$", var.context.name_prefix))
    error_message = "context.name_prefix must be 2-20 characters: lowercase letters, digits and hyphens, starting with a letter."
  }

  validation {
    condition     = can(regex("^[0-9]{12}$", var.context.account_id))
    error_message = "context.account_id must be a 12-digit AWS account ID."
  }

  validation {
    condition     = contains(["aws", "aws-cn", "aws-us-gov"], var.context.partition)
    error_message = "context.partition must be one of: aws, aws-cn, aws-us-gov."
  }

  validation {
    condition     = length(var.context.regions) > 0 && alltrue([for r in var.context.regions : can(regex("^[a-z]{2}(-[a-z]+)+-[0-9]$", r))])
    error_message = "context.regions must contain at least one valid AWS region name, e.g. eu-west-1."
  }

  validation {
    condition     = length(var.context.regions) == length(distinct(var.context.regions))
    error_message = "context.regions must not contain duplicates."
  }

  validation {
    condition     = contains(var.context.regions, var.context.home_region)
    error_message = "context.home_region must be one of context.regions."
  }

  validation {
    condition     = alltrue([for id in keys(var.context.controls) : can(regex("^[2-7](\\.[0-9]{1,2}){1,2}$", id))])
    error_message = "context.controls keys must be CIS control IDs such as \"4.2\" or \"6.1.1\"."
  }
}

locals {
  # Controls owned by this module (local.owned_controls is declared in each
  # module's main.tf). Anything not explicitly switched off is on.
  ctl = { for id in local.owned_controls : id => lookup(var.context.controls, id, true) }
}
