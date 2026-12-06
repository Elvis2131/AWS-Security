# 4.7 - VPC flow logs for every VPC in var.vpcs

locals {
  flow_log_vpcs    = local.ctl["4.7"] ? var.vpcs : {}
  flow_log_regions = toset([for vpc in values(local.flow_log_vpcs) : vpc.region])
}

resource "aws_cloudwatch_log_group" "flow_logs" {
  for_each = local.flow_log_regions

  region            = each.value
  name              = "/aws/vpc/${local.prefix}-flow-logs"
  retention_in_days = var.log_retention_days
  kms_key_id        = try(aws_kms_key.this[each.value].arn, null)
  tags              = var.context.tags
}

resource "aws_iam_role" "flow_logs" {
  count = length(local.flow_log_vpcs) > 0 ? 1 : 0

  name = "${local.prefix}-vpc-flow-logs"
  tags = var.context.tags

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Action    = "sts:AssumeRole"
      Principal = { Service = "vpc-flow-logs.amazonaws.com" }
      Condition = { StringEquals = { "aws:SourceAccount" = local.account_id } }
    }]
  })
}

resource "aws_iam_role_policy" "flow_logs" {
  count = length(local.flow_log_vpcs) > 0 ? 1 : 0

  name = "write-cloudwatch-logs"
  role = aws_iam_role.flow_logs[0].id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect   = "Allow"
      Action   = ["logs:CreateLogStream", "logs:PutLogEvents", "logs:DescribeLogGroups", "logs:DescribeLogStreams"]
      Resource = flatten([for lg in aws_cloudwatch_log_group.flow_logs : [lg.arn, "${lg.arn}:log-stream:*"]])
    }]
  })
}

resource "aws_flow_log" "this" {
  for_each = local.flow_log_vpcs

  region               = each.value.region
  vpc_id               = each.value.vpc_id
  traffic_type         = var.flow_log_traffic_type
  log_destination_type = "cloud-watch-logs"
  log_destination      = aws_cloudwatch_log_group.flow_logs[each.value.region].arn
  iam_role_arn         = aws_iam_role.flow_logs[0].arn

  tags = merge(var.context.tags, {
    Name = "${local.prefix}-${each.key}"
  })
}
