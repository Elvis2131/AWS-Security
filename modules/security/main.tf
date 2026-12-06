# -----------------------------------------------------------------------------
# Security services: AWS Security Hub (CIS 5.16) and the AWS Config managed
# rules that detect controls Terraform cannot enforce account-wide.
# Rules are declared as data in rules.tf.
# -----------------------------------------------------------------------------

locals {
  owned_controls = [
    "2.4", "2.5", "2.6", "2.10", "2.11", "2.12", "2.13", "2.14", "2.16",
    "3.1.1", "3.1.2", "3.1.4", "3.2.1", "3.2.2", "3.2.3", "3.2.4", "3.2.5", "3.3.1",
    "4.6", "4.7", "5.16",
    "6.1.1", "6.1.2", "6.2", "6.3", "6.4", "6.5", "6.7",
  ]

  regions = toset(var.context.regions)

  # A rule is deployed when at least one of the controls it covers is enabled.
  enabled_rules = {
    for name, rule in local.rules : name => rule
    if var.config_rules_enabled && anytrue([for id in rule.controls : local.ctl[id]])
  }

  # Account-global rules are evaluated once, in the home region.
  rule_instances = merge([
    for name, rule in local.enabled_rules : {
      for region in(rule.global ? [var.context.home_region] : var.context.regions) :
      "${region}/${name}" => merge(rule, { name = name, region = region })
    }
  ]...)

  securityhub_regions = local.ctl["5.16"] ? local.regions : toset([])

  standard_subscriptions = merge([
    for region in local.securityhub_regions : {
      for standard in var.securityhub_standards : "${region}/${standard}" => {
        region = region
        arn    = "arn:${var.context.partition}:securityhub:${region}::${standard}"
      }
    }
  ]...)
}

resource "aws_config_config_rule" "this" {
  for_each = local.rule_instances

  region           = each.value.region
  name             = "${var.context.name_prefix}-${each.value.name}"
  description      = "CIS ${join(", ", each.value.controls)}"
  input_parameters = length(each.value.parameters) > 0 ? jsonencode(each.value.parameters) : null
  tags             = merge(var.context.tags, { CisControls = join(" ", each.value.controls) })

  source {
    owner             = "AWS"
    source_identifier = each.value.identifier
  }
}

# 5.16 - AWS Security Hub
resource "aws_securityhub_account" "this" {
  for_each = local.securityhub_regions

  region                   = each.value
  enable_default_standards = var.securityhub_enable_default_standards
  auto_enable_controls     = true
}

resource "aws_securityhub_standards_subscription" "this" {
  for_each = local.standard_subscriptions

  region        = each.value.region
  standards_arn = each.value.arn

  depends_on = [aws_securityhub_account.this]
}
