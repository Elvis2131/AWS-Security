# Smallest useful deployment: CIS Level 1 in a single region.
#
#   terraform init && terraform plan
#
# In your own code, replace the relative source with the registry address and
# pin a version (see the README).

terraform {
  required_version = ">= 1.9.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 6.0.0, < 7.0.0"
    }
  }
}

# One provider configuration is enough: regional resources set their own
# `region` argument, so no provider aliases are needed.
provider "aws" {
  region = "eu-west-1"
}

module "cis" {
  source = "../.."

  cis_profile_level = 1
  home_region       = "eu-west-1"

  iam = {
    security_contact = {
      name  = "Security Operations"
      title = "Security Operations Centre"
      email = "security@example.com"
      phone = "+44 20 7946 0000"
    }
  }

  monitoring = {
    alarm_subscriptions = [
      { protocol = "email", endpoint = "security-alerts@example.com" },
    ]
  }

  # Optional cost guard rails: a monthly budget and cost anomaly reports.
  enabled_modules = {
    finops = true
  }

  finops = {
    monthly_budget_usd  = 500
    notification_emails = ["finops@example.com"]
  }
}

output "compliance_summary" {
  description = "Number of benchmark controls per status."
  value       = module.cis.compliance_summary
}

output "manual_controls" {
  description = "Controls that still need a documented process."
  value       = module.cis.manual_controls
}
