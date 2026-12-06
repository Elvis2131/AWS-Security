# 4.5 - customer-managed key per region (KMS keys are regional)
# 4.6 - automatic rotation of the backing key

locals {
  trail_name = "${local.prefix}-trail"
  trail_arn  = "arn:${local.partition}:cloudtrail:${local.home_region}:${local.account_id}:trail/${local.trail_name}"
}

resource "aws_kms_key" "this" {
  for_each = local.ctl["4.5"] ? toset(var.context.regions) : []

  region                  = each.value
  description             = "${local.prefix} audit log encryption (${each.value})"
  enable_key_rotation     = local.ctl["4.6"]
  deletion_window_in_days = 30
  tags                    = var.context.tags

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid       = "EnableIamPolicies"
        Effect    = "Allow"
        Principal = { AWS = "arn:${local.partition}:iam::${local.account_id}:root" }
        Action    = "kms:*"
        Resource  = "*"
      },
      {
        Sid       = "AllowCloudTrailEncrypt"
        Effect    = "Allow"
        Principal = { Service = "cloudtrail.amazonaws.com" }
        Action    = ["kms:GenerateDataKey*", "kms:DescribeKey"]
        Resource  = "*"
        Condition = { StringEquals = { "aws:SourceArn" = local.trail_arn } }
      },
      {
        Sid       = "AllowCloudWatchLogs"
        Effect    = "Allow"
        Principal = { Service = "logs.${each.value}.amazonaws.com" }
        Action    = ["kms:Encrypt*", "kms:Decrypt*", "kms:ReEncrypt*", "kms:GenerateDataKey*", "kms:Describe*"]
        Resource  = "*"
        Condition = {
          ArnLike = { "kms:EncryptionContext:aws:logs:arn" = "arn:${local.partition}:logs:${each.value}:${local.account_id}:log-group:*" }
        }
      },
      {
        Sid       = "AllowAuditServices"
        Effect    = "Allow"
        Principal = { Service = ["config.amazonaws.com", "cloudwatch.amazonaws.com", "sns.amazonaws.com"] }
        Action    = ["kms:Decrypt", "kms:GenerateDataKey*"]
        Resource  = "*"
        Condition = { StringEquals = { "aws:SourceAccount" = local.account_id } }
      },
    ]
  })
}

resource "aws_kms_alias" "this" {
  for_each = aws_kms_key.this

  region        = each.key
  name          = "alias/${local.prefix}-audit-logs"
  target_key_id = each.value.key_id
}
