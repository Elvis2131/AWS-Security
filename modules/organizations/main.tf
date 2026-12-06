# -----------------------------------------------------------------------------
# CIS section 2.1 - AWS Organizations. Apply from the management account.
# -----------------------------------------------------------------------------

locals {
  owned_controls = ["2.1.1", "2.1.2", "2.1.6"]

  exempt_condition = length(var.guardrail_exempt_principal_arns) > 0 ? {
    ArnNotLike = { "aws:PrincipalArn" = var.guardrail_exempt_principal_arns }
  } : {}

  # Services that are global or only reachable through us-east-1.
  region_exempt_services = [
    "account:*", "billing:*", "budgets:*", "ce:*", "cloudfront:*", "globalaccelerator:*",
    "health:*", "iam:*", "organizations:*", "route53:*", "route53domains:*", "shield:*",
    "sso:*", "sts:*", "support:*", "trustedadvisor:*", "waf:*",
  ]

  guardrail_statements = concat(
    [
      merge(
        {
          Sid      = "DenyLeavingOrganization"
          Effect   = "Deny"
          Action   = "organizations:LeaveOrganization"
          Resource = "*"
        },
        length(local.exempt_condition) > 0 ? { Condition = local.exempt_condition } : {},
      ),
      merge(
        {
          Sid    = "ProtectSecurityServices"
          Effect = "Deny"
          Action = [
            "access-analyzer:DeleteAnalyzer",
            "cloudtrail:DeleteTrail",
            "cloudtrail:PutEventSelectors",
            "cloudtrail:StopLogging",
            "cloudtrail:UpdateTrail",
            "config:DeleteConfigurationRecorder",
            "config:DeleteDeliveryChannel",
            "config:StopConfigurationRecorder",
            "ec2:DisableEbsEncryptionByDefault",
            "guardduty:DeleteDetector",
            "guardduty:DisassociateFromMasterAccount",
            "s3:PutAccountPublicAccessBlock",
            "securityhub:DisableSecurityHub",
            "securityhub:DisassociateFromMasterAccount",
          ]
          Resource = "*"
        },
        length(local.exempt_condition) > 0 ? { Condition = local.exempt_condition } : {},
      ),
    ],
    var.guardrail_deny_root_user ? [
      {
        Sid       = "DenyRootUser"
        Effect    = "Deny"
        Action    = "*"
        Resource  = "*"
        Condition = { StringLike = { "aws:PrincipalArn" = "arn:${var.context.partition}:iam::*:root" } }
      },
    ] : [],
    length(var.guardrail_allowed_regions) > 0 ? [
      {
        Sid       = "DenyUnapprovedRegions"
        Effect    = "Deny"
        NotAction = local.region_exempt_services
        Resource  = "*"
        Condition = merge(
          { StringNotEquals = { "aws:RequestedRegion" = var.guardrail_allowed_regions } },
          local.exempt_condition,
        )
      },
    ] : [],
  )
}

# 2.1.1 - centralized root access
resource "aws_iam_organizations_features" "this" {
  count = local.ctl["2.1.1"] ? 1 : 0

  enabled_features = var.centralized_root_features
}

# 2.1.2 - authorization guardrails
resource "aws_organizations_policy" "guardrail" {
  count = local.ctl["2.1.2"] ? 1 : 0

  name        = "${var.context.name_prefix}-baseline-guardrail"
  description = "Baseline security guardrail (CIS 2.1.2)."
  type        = "SERVICE_CONTROL_POLICY"
  tags        = var.context.tags

  content = jsonencode({
    Version   = "2012-10-17"
    Statement = local.guardrail_statements
  })
}

resource "aws_organizations_policy_attachment" "guardrail" {
  for_each = local.ctl["2.1.2"] ? toset(var.guardrail_target_ids) : []

  policy_id = aws_organizations_policy.guardrail[0].id
  target_id = each.value
}

# 2.1.6 - delegated administrators for Organizations-integrated services
resource "aws_organizations_delegated_administrator" "this" {
  for_each = local.ctl["2.1.6"] ? var.delegated_administrators : {}

  service_principal = each.key
  account_id        = each.value
}
