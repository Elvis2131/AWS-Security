# 7.2.4 - baseline guardrail enforcing every content filter and prompt-attack
# 7.2.5 - sensitive-information (PII) policy
# 7.2.6 - contextual grounding and relevance checks

resource "aws_bedrock_guardrail" "baseline" {
  for_each = local.ctl["7.2.4"] ? local.regions : toset([])

  region                    = each.value
  name                      = "${local.prefix}-baseline"
  description               = "Organization baseline guardrail (CIS 7.2.4)."
  blocked_input_messaging   = var.guardrail_blocked_message
  blocked_outputs_messaging = var.guardrail_blocked_message
  tags                      = var.context.tags

  content_policy_config {
    dynamic "filters_config" {
      for_each = var.guardrail_filter_strengths
      content {
        type           = filters_config.key
        input_strength = filters_config.value
        # Prompt attack is evaluated on input only.
        output_strength = filters_config.key == "PROMPT_ATTACK" ? "NONE" : filters_config.value
      }
    }
  }

  dynamic "sensitive_information_policy_config" {
    for_each = local.ctl["7.2.5"] ? [var.guardrail_pii_entities] : []
    content {
      dynamic "pii_entities_config" {
        for_each = sensitive_information_policy_config.value
        content {
          type   = pii_entities_config.key
          action = pii_entities_config.value
        }
      }
    }
  }

  dynamic "contextual_grounding_policy_config" {
    for_each = local.ctl["7.2.6"] ? [1] : []
    content {
      filters_config {
        type      = "GROUNDING"
        threshold = var.guardrail_grounding_threshold
      }
      filters_config {
        type      = "RELEVANCE"
        threshold = var.guardrail_relevance_threshold
      }
    }
  }
}

# Publish an immutable version so workloads can pin it.
resource "aws_bedrock_guardrail_version" "baseline" {
  for_each = aws_bedrock_guardrail.baseline

  region        = each.key
  guardrail_arn = each.value.guardrail_arn
  description   = "Managed by Terraform"
  skip_destroy  = true
}
