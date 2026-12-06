# -----------------------------------------------------------------------------
# CIS section 7 - Machine Learning (Amazon Bedrock)
#   logging.tf    7.1.5, 7.4.2, 7.4.3
#   guardrail.tf  7.2.4, 7.2.5, 7.2.6
#   network.tf    7.5.1
#   scp.tf        7.1.4
# -----------------------------------------------------------------------------

locals {
  owned_controls = ["7.1.4", "7.1.5", "7.2.4", "7.2.5", "7.2.6", "7.4.2", "7.4.3", "7.5.1"]

  prefix     = var.context.name_prefix
  account_id = var.context.account_id
  partition  = var.context.partition
  regions    = toset(var.context.regions)

  invoke_actions = [
    "bedrock:InvokeModel",
    "bedrock:InvokeModelWithResponseStream",
    "bedrock:Converse",
    "bedrock:ConverseStream",
  ]
}
