data "aws_caller_identity" "current" {}
data "aws_partition" "current" {}

locals {
  # ---------------------------------------------------------------------------
  # Control catalog: the single source of truth for what the benchmark contains.
  # ---------------------------------------------------------------------------
  catalog = yamldecode(file("${path.module}/controls.yaml")).controls

  # A control is selected when it is inside the chosen profile level and has
  # not been switched off individually.
  selected = {
    for id, control in local.catalog :
    id => control.level <= var.cis_profile_level && !contains(var.disabled_controls, id)
  }

  # Cross-module control: Bedrock data events are recorded by the logging
  # module's trail but only make sense when machine learning is in scope.
  controls = merge(local.selected, {
    "7.4.1" = local.selected["7.4.1"] && var.enabled_modules.machine_learning
  })

  context = {
    name_prefix = var.name_prefix
    account_id  = data.aws_caller_identity.current.account_id
    partition   = data.aws_partition.current.partition
    home_region = var.home_region
    regions     = coalesce(var.regions, [var.home_region])
    controls    = local.controls
    tags = merge(
      {
        ManagedBy = "terraform"
        Benchmark = "cis-aws-foundations-7.1.0"
      },
      var.tags,
    )
  }

  # ---------------------------------------------------------------------------
  # Wiring between modules
  # ---------------------------------------------------------------------------
  kms_key_arns      = try(module.logging[0].kms_key_arns, {})
  access_log_bucket = try(module.logging[0].access_log_bucket_name, null)

  # The monitoring module needs a CloudTrail log group: either the one managed
  # by the logging module or one supplied by the caller.
  trail_managed         = var.enabled_modules.logging && local.controls["4.1"]
  monitoring_deployable = local.trail_managed || var.monitoring.cloudtrail_log_group_name != null

  # ---------------------------------------------------------------------------
  # Compliance view
  # ---------------------------------------------------------------------------
  control_status = {
    for id, control in local.catalog : id => {
      title  = control.title
      level  = control.level
      module = control.module
      status = (
        control.implementation == "manual" ? "manual" :
        control.level > var.cis_profile_level ? "out-of-profile" :
        !local.selected[id] ? "disabled" :
        !local.controls[id] ? "module-disabled" :
        !var.enabled_modules[control.module] ? "module-disabled" :
        control.module == "monitoring" && !local.monitoring_deployable ? "module-disabled" :
        control.implementation
      )
    }
  }
}
