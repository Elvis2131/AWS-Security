# 7.5.1 - Bedrock interface VPC endpoints with private DNS and a scoped policy

locals {
  endpoint_vpcs = local.ctl["7.5.1"] ? { for name, vpc in var.vpcs : name => vpc if length(vpc.subnet_ids) > 0 } : {}

  endpoints = merge([
    for name, vpc in local.endpoint_vpcs : {
      for service, actions in var.endpoint_actions : "${name}/${service}" => {
        vpc_name = name
        vpc      = vpc
        service  = service
        actions  = actions
      }
    }
  ]...)
}

resource "aws_security_group" "endpoints" {
  for_each = local.endpoint_vpcs

  region      = each.value.region
  name        = "${local.prefix}-bedrock-endpoints"
  description = "HTTPS from workload subnets to the Bedrock interface endpoints"
  vpc_id      = each.value.vpc_id
  tags        = merge(var.context.tags, { Name = "${local.prefix}-bedrock-endpoints" })

  lifecycle {
    precondition {
      condition     = length(each.value.cidr_blocks) > 0
      error_message = "vpcs[\"${each.key}\"].cidr_blocks must list the CIDRs allowed to reach the Bedrock endpoints (CIS 7.5.1)."
    }
    precondition {
      condition     = length(var.endpoint_allowed_principal_arns) > 0
      error_message = "endpoint_allowed_principal_arns must name the principals that call Bedrock; an endpoint open to every principal fails CIS 7.5.1."
    }
  }
}

resource "aws_vpc_security_group_ingress_rule" "endpoints" {
  for_each = merge([
    for name, vpc in local.endpoint_vpcs : { for cidr in vpc.cidr_blocks : "${name}/${cidr}" => { vpc_name = name, region = vpc.region, cidr = cidr } }
  ]...)

  region            = each.value.region
  security_group_id = aws_security_group.endpoints[each.value.vpc_name].id
  description       = "HTTPS from ${each.value.cidr}"
  cidr_ipv4         = each.value.cidr
  ip_protocol       = "tcp"
  from_port         = 443
  to_port           = 443
}

resource "aws_vpc_endpoint" "bedrock" {
  for_each = local.endpoints

  region              = each.value.vpc.region
  vpc_id              = each.value.vpc.vpc_id
  vpc_endpoint_type   = "Interface"
  service_name        = "com.amazonaws.${each.value.vpc.region}.${each.value.service}"
  subnet_ids          = each.value.vpc.subnet_ids
  security_group_ids  = [aws_security_group.endpoints[each.value.vpc_name].id]
  private_dns_enabled = true
  tags                = merge(var.context.tags, { Name = "${local.prefix}-${each.value.service}" })

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Sid       = "AllowScopedBedrockAccess"
      Effect    = "Allow"
      Principal = { AWS = var.endpoint_allowed_principal_arns }
      Action    = each.value.actions
      Resource  = "*"
    }]
  })
}
