# 7.4.2 - model invocation logging in every region
# 7.4.3 - mask sensitive data at the log destination
# 7.1.5 - the service role pins aws:SourceAccount and aws:SourceArn

locals {
  logging_regions = local.ctl["7.4.2"] ? local.regions : toset([])

  # Confused-deputy guard. Switching 7.1.5 off leaves the bare service trust.
  bedrock_trust_condition = local.ctl["7.1.5"] ? {
    Condition = {
      StringEquals = { "aws:SourceAccount" = local.account_id }
      ArnLike      = { "aws:SourceArn" = [for r in var.context.regions : "arn:${local.partition}:bedrock:${r}:${local.account_id}:*"] }
    }
  } : {}

  data_identifier_arns = [for id in var.log_data_identifiers : "arn:${local.partition}:dataprotection::aws:data-identifier/${id}"]
}

resource "aws_cloudwatch_log_group" "invocations" {
  for_each = local.logging_regions

  region            = each.value
  name              = "/aws/bedrock/${local.prefix}-model-invocations"
  retention_in_days = var.log_retention_days
  kms_key_id        = lookup(var.kms_key_arns, each.value, null)
  tags              = var.context.tags
}

# Attached before logging is switched on so data is masked from first ingestion.
resource "aws_cloudwatch_log_data_protection_policy" "invocations" {
  for_each = local.ctl["7.4.3"] ? aws_cloudwatch_log_group.invocations : {}

  region         = each.key
  log_group_name = each.value.name

  policy_document = jsonencode({
    Name    = "${local.prefix}-bedrock-invocation-log-protection"
    Version = "2021-06-01"
    Statement = [
      {
        Sid            = "audit"
        DataIdentifier = local.data_identifier_arns
        Operation      = { Audit = { FindingsDestination = {} } }
      },
      {
        Sid            = "deidentify"
        DataIdentifier = local.data_identifier_arns
        Operation      = { Deidentify = { MaskConfig = {} } }
      },
    ]
  })
}

resource "aws_iam_role" "invocation_logging" {
  count = length(local.logging_regions) > 0 ? 1 : 0

  name = "${local.prefix}-bedrock-invocation-logging"
  tags = var.context.tags

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [merge(
      {
        Sid       = "BedrockConfusedDeputyGuard"
        Effect    = "Allow"
        Action    = "sts:AssumeRole"
        Principal = { Service = "bedrock.amazonaws.com" }
      },
      local.bedrock_trust_condition,
    )]
  })
}

resource "aws_iam_role_policy" "invocation_logging" {
  count = length(local.logging_regions) > 0 ? 1 : 0

  name = "write-invocation-logs"
  role = aws_iam_role.invocation_logging[0].id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect   = "Allow"
      Action   = ["logs:CreateLogStream", "logs:PutLogEvents"]
      Resource = [for lg in aws_cloudwatch_log_group.invocations : "${lg.arn}:log-stream:aws/bedrock/modelinvocations"]
    }]
  })
}

resource "aws_bedrock_model_invocation_logging_configuration" "this" {
  for_each = local.logging_regions

  region = each.value

  logging_config {
    text_data_delivery_enabled      = var.logged_modalities.text
    image_data_delivery_enabled     = var.logged_modalities.image
    embedding_data_delivery_enabled = var.logged_modalities.embedding
    video_data_delivery_enabled     = var.logged_modalities.video

    cloudwatch_config {
      log_group_name = aws_cloudwatch_log_group.invocations[each.value].name
      role_arn       = aws_iam_role.invocation_logging[0].arn
    }
  }

  depends_on = [
    aws_iam_role_policy.invocation_logging,
    aws_cloudwatch_log_data_protection_policy.invocations,
  ]
}
