# -----------------------------------------------------------------------------
# CIS section 5 - Monitoring
# Every control 5.1-5.15 is one metric filter plus one alarm. They are declared
# as data in alarms.tf and created by the two for_each resources below.
# -----------------------------------------------------------------------------

locals {
  owned_controls = [for n in range(1, 16) : "5.${n}"]

  enabled_alarms = { for id, alarm in local.alarms : id => alarm if local.ctl[id] }
  create_topic   = var.existing_sns_topic_arn == null && length(local.enabled_alarms) > 0
  topic_arn      = var.existing_sns_topic_arn != null ? var.existing_sns_topic_arn : one(aws_sns_topic.alarms[*].arn)
}

resource "aws_sns_topic" "alarms" {
  count = local.create_topic ? 1 : 0

  region            = var.context.home_region
  name              = "${var.context.name_prefix}-security-alarms"
  kms_master_key_id = coalesce(var.kms_key_arn, "alias/aws/sns")
  tags              = var.context.tags
}

resource "aws_sns_topic_policy" "alarms" {
  count = local.create_topic ? 1 : 0

  region = var.context.home_region
  arn    = aws_sns_topic.alarms[0].arn

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid       = "AllowCloudWatchAlarms"
        Effect    = "Allow"
        Principal = { Service = "cloudwatch.amazonaws.com" }
        Action    = "sns:Publish"
        Resource  = aws_sns_topic.alarms[0].arn
        Condition = { StringEquals = { "aws:SourceAccount" = var.context.account_id } }
      },
      {
        Sid       = "DenyInsecureTransport"
        Effect    = "Deny"
        Principal = "*"
        Action    = "sns:Publish"
        Resource  = aws_sns_topic.alarms[0].arn
        Condition = { Bool = { "aws:SecureTransport" = "false" } }
      },
    ]
  })
}

resource "aws_sns_topic_subscription" "alarms" {
  for_each = local.create_topic ? { for s in var.alarm_subscriptions : "${s.protocol}:${s.endpoint}" => s } : {}

  region    = var.context.home_region
  topic_arn = aws_sns_topic.alarms[0].arn
  protocol  = each.value.protocol
  endpoint  = each.value.endpoint
}

resource "aws_cloudwatch_log_metric_filter" "this" {
  for_each = local.enabled_alarms

  region         = var.context.home_region
  name           = "${var.context.name_prefix}-${each.value.name}"
  log_group_name = var.cloudtrail_log_group_name
  pattern        = each.value.pattern

  metric_transformation {
    name      = each.value.name
    namespace = var.metric_namespace
    value     = "1"
  }
}

resource "aws_cloudwatch_metric_alarm" "this" {
  for_each = local.enabled_alarms

  region              = var.context.home_region
  alarm_name          = "${var.context.name_prefix}-${each.value.name}"
  alarm_description   = "CIS ${each.key}: ${each.value.description}"
  namespace           = var.metric_namespace
  metric_name         = aws_cloudwatch_log_metric_filter.this[each.key].metric_transformation[0].name
  statistic           = "Sum"
  period              = var.alarm_period_seconds
  evaluation_periods  = 1
  threshold           = lookup(var.alarm_thresholds, each.key, 1)
  comparison_operator = "GreaterThanOrEqualToThreshold"
  treat_missing_data  = "notBreaching"
  alarm_actions       = [local.topic_arn]
  tags                = merge(var.context.tags, { CisControl = each.key })
}
