# Smallest useful deployment: CIS Level 1 in a single region.
# terraform plan -var-file=examples/minimal.tfvars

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
