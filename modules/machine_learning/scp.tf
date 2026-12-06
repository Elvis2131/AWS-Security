# 7.1.4 - deny invocation of any model outside the approved list.
# Created only when both the approved list and the targets are provided.

locals {
  scp_enabled = local.ctl["7.1.4"] && length(var.approved_model_arns) > 0 && length(var.scp_target_ids) > 0
}

resource "aws_organizations_policy" "approved_models" {
  count = local.scp_enabled ? 1 : 0

  name        = "${local.prefix}-bedrock-approved-models"
  description = "Deny Bedrock model invocation outside the approved model list (CIS 7.1.4)."
  type        = "SERVICE_CONTROL_POLICY"
  tags        = var.context.tags

  content = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Sid         = "DenyUnapprovedModels"
      Effect      = "Deny"
      Action      = local.invoke_actions
      NotResource = var.approved_model_arns
    }]
  })
}

resource "aws_organizations_policy_attachment" "approved_models" {
  for_each = local.scp_enabled ? toset(var.scp_target_ids) : []

  policy_id = aws_organizations_policy.approved_models[0].id
  target_id = each.value
}
