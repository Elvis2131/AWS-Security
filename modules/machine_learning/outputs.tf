output "invocation_log_group_names" {
  description = "Map of region => CloudWatch log group receiving Bedrock model invocation logs."
  value       = { for region, lg in aws_cloudwatch_log_group.invocations : region => lg.name }
}

output "invocation_logging_role_arn" {
  description = "ARN of the role Bedrock assumes to write invocation logs (null when control 7.4.2 is off)."
  value       = one(aws_iam_role.invocation_logging[*].arn)
}

output "guardrails" {
  description = "Map of region => baseline guardrail ARN and published version, for workloads to attach (CIS 7.2.1)."
  value = {
    for region, g in aws_bedrock_guardrail.baseline : region => {
      arn     = g.guardrail_arn
      version = aws_bedrock_guardrail_version.baseline[region].version
    }
  }
}

output "endpoint_ids" {
  description = "Map of \"<vpc name>/<service>\" => Bedrock interface endpoint ID."
  value       = { for key, e in aws_vpc_endpoint.bedrock : key => e.id }
}

output "approved_models_policy_id" {
  description = "ID of the approved-model SCP (null when it is not created)."
  value       = one(aws_organizations_policy.approved_models[*].id)
}
