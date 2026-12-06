# -----------------------------------------------------------------------------
# CIS section 6 - Networking (per-VPC controls)
# -----------------------------------------------------------------------------

locals {
  owned_controls = ["6.5", "6.8"]

  gateway_endpoints = merge([
    for name, vpc in var.vpcs : {
      for service in var.gateway_endpoint_services : "${name}/${service}" => {
        vpc     = vpc
        service = service
      }
    } if length(vpc.route_table_ids) > 0
  ]...)
}

# 6.5 - the default security group restricts all traffic.
# Declaring the resource without ingress/egress blocks removes every rule.
resource "aws_default_security_group" "this" {
  for_each = local.ctl["6.5"] ? var.vpcs : {}

  region = each.value.region
  vpc_id = each.value.vpc_id

  tags = merge(var.context.tags, {
    Name = "DO NOT USE - default security group"
  })
}

# 6.8 - gateway endpoints keep S3/DynamoDB traffic on the AWS network
resource "aws_vpc_endpoint" "gateway" {
  for_each = local.ctl["6.8"] ? local.gateway_endpoints : {}

  region            = each.value.vpc.region
  vpc_id            = each.value.vpc.vpc_id
  vpc_endpoint_type = "Gateway"
  service_name      = "com.amazonaws.${each.value.vpc.region}.${each.value.service}"
  route_table_ids   = each.value.vpc.route_table_ids

  tags = merge(var.context.tags, {
    Name = "${var.context.name_prefix}-${each.value.service}-gateway"
  })
}
