# -----------------------------------------------------------------------------
# FinOps: cost visibility and guard rails for the account.
# Not part of the CIS benchmark, so features are switched with var.features
# instead of control IDs.
# -----------------------------------------------------------------------------

locals {
  prefix = var.context.name_prefix

  # Account budget (key "account") plus one budget per listed service.
  budgets = var.features.budgets ? merge(
    var.monthly_budget_usd != null ? { account = { amount = var.monthly_budget_usd, service = null } } : {},
    { for service, amount in var.service_budgets_usd : service => { amount = amount, service = service } },
  ) : {}

  anomaly_detection = var.features.anomaly_detection
}

# Budgets: alert before and when spend exceeds the plan
resource "aws_budgets_budget" "this" {
  for_each = local.budgets

  name         = each.value.service == null ? "${local.prefix}-monthly-account" : "${local.prefix}-monthly-${lower(replace(each.key, "/[^A-Za-z0-9]+/", "-"))}"
  budget_type  = "COST"
  time_unit    = "MONTHLY"
  limit_amount = tostring(each.value.amount)
  limit_unit   = "USD"
  tags         = var.context.tags

  dynamic "cost_filter" {
    for_each = each.value.service == null ? [] : [each.value.service]
    content {
      name   = "Service"
      values = [cost_filter.value]
    }
  }

  dynamic "notification" {
    for_each = var.budget_alerts
    content {
      comparison_operator        = "GREATER_THAN"
      threshold                  = notification.value.threshold_percent
      threshold_type             = "PERCENTAGE"
      notification_type          = notification.value.type
      subscriber_email_addresses = var.notification_emails
    }
  }
}

# Cost Anomaly Detection: catch spend nobody planned for
resource "aws_ce_anomaly_monitor" "services" {
  count = local.anomaly_detection ? 1 : 0

  name              = "${local.prefix}-services"
  monitor_type      = "DIMENSIONAL"
  monitor_dimension = "SERVICE"
  tags              = var.context.tags
}

resource "aws_ce_anomaly_subscription" "this" {
  count = local.anomaly_detection ? 1 : 0

  name             = "${local.prefix}-anomalies"
  frequency        = var.anomaly_frequency
  monitor_arn_list = [aws_ce_anomaly_monitor.services[0].arn]
  tags             = var.context.tags

  dynamic "subscriber" {
    for_each = toset(var.notification_emails)
    content {
      type    = "EMAIL"
      address = subscriber.value
    }
  }

  threshold_expression {
    dimension {
      key           = "ANOMALY_TOTAL_IMPACT_ABSOLUTE"
      match_options = ["GREATER_THAN_OR_EQUAL"]
      values        = [tostring(var.anomaly_threshold_usd)]
    }
  }
}

# Cost allocation tags: make spend attributable to owners
resource "aws_ce_cost_allocation_tag" "this" {
  for_each = var.features.cost_allocation_tags ? toset(var.cost_allocation_tag_keys) : []

  tag_key = each.value
  status  = "Active"
}

# Compute Optimizer: free right-sizing recommendations
resource "aws_computeoptimizer_enrollment_status" "this" {
  count = var.features.compute_optimizer ? 1 : 0

  status = "Active"
}

check "account_budget_is_set" {
  assert {
    condition     = !var.features.budgets || var.monthly_budget_usd != null
    error_message = "The budgets feature is on but monthly_budget_usd is not set, so the account has no overall budget."
  }
}
