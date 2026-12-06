# -----------------------------------------------------------------------------
# CIS section 2 - Identity and Access Management
# -----------------------------------------------------------------------------

locals {
  owned_controls = ["2.3", "2.8", "2.9", "2.15", "2.18"]

  support_role_name = coalesce(var.support_role_name, "${var.context.name_prefix}-aws-support")
  support_role_principals = coalescelist(
    var.support_role_trusted_principals,
    ["arn:${var.context.partition}:iam::${var.context.account_id}:root"],
  )
}

# 2.3 - security contact information is registered
resource "aws_account_alternate_contact" "security" {
  count = local.ctl["2.3"] && var.security_contact != null ? 1 : 0

  alternate_contact_type = "SECURITY"
  name                   = var.security_contact.name
  title                  = var.security_contact.title
  email_address          = var.security_contact.email
  phone_number           = var.security_contact.phone
}

# 2.8 / 2.9 - password policy (one AWS resource carries both controls)
resource "aws_iam_account_password_policy" "this" {
  count = local.ctl["2.8"] || local.ctl["2.9"] ? 1 : 0

  minimum_password_length        = local.ctl["2.8"] ? var.password_minimum_length : null
  password_reuse_prevention      = local.ctl["2.9"] ? var.password_reuse_prevention : null
  max_password_age               = var.password_max_age_days
  require_lowercase_characters   = true
  require_uppercase_characters   = true
  require_numbers                = true
  require_symbols                = true
  allow_users_to_change_password = true
}

# 2.15 - support role
resource "aws_iam_role" "support" {
  count = local.ctl["2.15"] ? 1 : 0

  name        = local.support_role_name
  description = "Manage incidents with AWS Support (CIS 2.15)."
  tags        = var.context.tags

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Sid       = "AllowSupportAccess"
      Effect    = "Allow"
      Action    = "sts:AssumeRole"
      Principal = { AWS = local.support_role_principals }
    }]
  })
}

resource "aws_iam_role_policy_attachment" "support" {
  count = local.ctl["2.15"] ? 1 : 0

  role       = aws_iam_role.support[0].name
  policy_arn = "arn:${var.context.partition}:iam::aws:policy/AWSSupportAccess"
}

# 2.18 - IAM External Access Analyzer in every region
resource "aws_accessanalyzer_analyzer" "this" {
  for_each = local.ctl["2.18"] ? toset(var.context.regions) : []

  region        = each.value
  analyzer_name = "${var.context.name_prefix}-external-access-${each.value}"
  type          = var.access_analyzer_type
  tags          = var.context.tags
}
