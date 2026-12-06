# Everything on: CIS Level 2, several regions, per-VPC controls, AWS
# Organizations guardrails and the Amazon Bedrock controls.
# terraform plan -var-file=examples/complete.tfvars
#
# The organizations module must be applied from the management account.

cis_profile_level = 2
name_prefix       = "acme-cis"
home_region       = "eu-west-1"
regions           = ["eu-west-1", "eu-west-2", "us-east-1"]

tags = {
  Owner       = "platform-security"
  Environment = "shared"
}

enabled_modules = {
  organizations    = true
  machine_learning = true
  finops           = true
}

# Individual opt-outs, e.g. when AWS Control Tower already manages AWS Config:
# disabled_controls = ["4.3"]

vpcs = {
  app = {
    vpc_id          = "vpc-0123456789abcdef0"
    region          = "eu-west-1"
    cidr_blocks     = ["10.0.0.0/16"]
    subnet_ids      = ["subnet-0123456789abcdef0", "subnet-0fedcba9876543210"]
    route_table_ids = ["rtb-0123456789abcdef0"]
  }
  data = {
    vpc_id = "vpc-0fedcba9876543210"
    region = "us-east-1"
  }
}

iam = {
  security_contact = {
    name  = "Security Operations"
    title = "Security Operations Centre"
    email = "security@example.com"
    phone = "+44 20 7946 0000"
  }
  password_minimum_length = 16
}

organizations = {
  guardrail_target_ids            = ["ou-ab12-abcdefgh"]
  guardrail_allowed_regions       = ["eu-west-1", "eu-west-2", "us-east-1"]
  guardrail_exempt_principal_arns = ["arn:aws:iam::*:role/platform-admin"]
  delegated_administrators = {
    "cloudtrail.amazonaws.com"  = "111122223333"
    "securityhub.amazonaws.com" = "111122223333"
  }
}

storage = {
  buckets = {
    artifacts = {}
    reports   = { expiration_days = 365 }
  }
}

logging = {
  log_retention_days     = 731
  s3_log_expiration_days = 2555
  s3_log_transition_days = 90 # archive to Glacier Instant Retrieval
  flow_log_traffic_type  = "ALL"
}

monitoring = {
  alarm_subscriptions = [
    { protocol = "email", endpoint = "security-alerts@example.com" },
  ]
  alarm_thresholds = { "5.1" = 5 }
  sso_in_use       = true
}

compute = {
  imds_hop_limit = 2
}

security = {
  additional_admin_ports = [5985, 5986]
}

machine_learning = {
  approved_model_arns             = ["arn:aws:bedrock:*::foundation-model/anthropic.*"]
  scp_target_ids                  = ["ou-ab12-abcdefgh"]
  endpoint_allowed_principal_arns = ["arn:aws:iam::444455556666:role/genai-app"]
}

# Cost governance (not part of the CIS benchmark).
finops = {
  monthly_budget_usd  = 5000
  notification_emails = ["finops@example.com"]
  service_budgets_usd = {
    "Amazon Bedrock" = 500
  }
  anomaly_threshold_usd    = 200
  cost_allocation_tag_keys = ["Owner", "Environment"]
}
