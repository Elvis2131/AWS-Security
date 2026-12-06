# FinOps guide

Two things are covered here: the cost guard rails this project can deploy,
and how to keep the cost of the security baseline itself under control.

FinOps is not part of the CIS benchmark. It does not appear in
[CONTROLS.md](CONTROLS.md) or in the `control_status` output.

## Cost guard rails: the finops module

Off by default. Switch it on and give it a budget and recipients:

```hcl
enabled_modules = {
  finops = true
}

finops = {
  monthly_budget_usd  = 2000
  notification_emails = ["finops@example.com"]
}
```

| Feature | Default | What you get |
| --- | --- | --- |
| `budgets` | on | Monthly account budget with alerts at 80% and 100% of actual spend and 100% of forecasted spend. Add per-service budgets with `service_budgets_usd`. |
| `anomaly_detection` | on | Daily email when an unusual spend pattern reaches `anomaly_threshold_usd` (default 100). |
| `compute_optimizer` | on | Right-sizing recommendations for EC2, EBS, Lambda and more. |
| `cost_allocation_tags` | on | Activates the keys in `cost_allocation_tag_keys` (none by default). |

Switch a feature off individually:

```hcl
finops = {
  features = { compute_optimizer = false }
}
```

Things to know before applying:

- **Recipients are mandatory.** The plan fails if budgets or anomaly
  detection are on without `notification_emails`.
- **Existing anomaly monitor.** An account can have only one monitor across
  all AWS services, and newer accounts get one automatically. If yours has
  one, import it or set `features = { anomaly_detection = false }`.
- **Cost allocation tags.** A tag key can only be activated after it has
  appeared on a billed resource (this can take up to 24 hours), and in an
  organization only the management account can activate it.
- **Budgets and anomaly detection are free** for this usage; Compute Optimizer's
  default recommendations are free too.

Every resource this project creates is tagged `ManagedBy = terraform` and
`Benchmark = cis-aws-foundations-7.1.0`, plus your own `tags`. Activate
`Benchmark` as a cost allocation tag to see what the baseline costs.

## What the security baseline costs, and the switches that reduce it

Most of the baseline is free or close to it (password policy, alarms within
the free tier, EBS encryption, IMDSv2 defaults, Block Public Access). The
items below are the ones that show up on a bill, roughly in order of impact.

| Cost driver | Billed by | How to reduce it |
| --- | --- | --- |
| AWS Config (4.3) | Configuration items recorded and rule evaluations, per region | List only regions you use in `regions`. Under Control Tower, disable 4.3. Set `security.config_rules_enabled = false` to drop the detective rules. |
| CloudTrail S3 data events (4.8, 4.9) | Events recorded | Limit to sensitive buckets with `logging.s3_data_event_bucket_arns`, or disable 4.9 (reads are usually the bulk). |
| Security Hub (5.16) | Security checks and findings ingested, per region | Subscribe only to the standards you act on in `security.securityhub_standards`. |
| Amazon Macie (3.1.3) | Buckets inventoried and data scanned | Enabling Macie only inventories buckets; discovery jobs are what cost money. Disable 3.1.3 if another tool classifies data. |
| VPC flow logs (4.7) | Log data ingested | Keep `logging.flow_log_traffic_type = "REJECT"` (the default) rather than `ALL`. |
| CloudWatch Logs retention | Data stored | Lower `logging.log_retention_days` and `machine_learning.log_retention_days` to what your policy requires. |
| Audit buckets | Data stored | Archive with `logging.s3_log_transition_days` and expire with `logging.s3_log_expiration_days`. |
| KMS keys (4.5) | One key per region | Fewer regions means fewer keys. S3 bucket keys are already enabled to cut KMS request charges. |
| Bedrock invocation logs (7.4.2) | Log data ingested | Disable modalities you do not need in `machine_learning.logged_modalities`. |
| Interface VPC endpoints (7.5.1) | Per endpoint, per AZ, per hour | List only the API families you call in `machine_learning.endpoint_actions`, and only the subnets you need. |

Gateway endpoints for S3 and DynamoDB (6.8) are free and reduce NAT gateway
data charges, so they usually save money.

### Archiving audit logs

```hcl
logging = {
  s3_log_transition_days = 90     # move to Glacier Instant Retrieval after 90 days
  s3_log_expiration_days = 2555   # delete after 7 years
}
```

Glacier Instant Retrieval keeps logs readable in milliseconds for
investigations. Other classes are available through
`logging.s3_log_transition_storage_class`. Archive classes charge a minimum
storage duration and a retrieval fee, so do not archive logs you query often.

### Choosing a profile level with cost in mind

CIS Level 1 deploys no CMKs, no AWS Config, no Security Hub, no Macie and no
flow logs, so it is the cheap starting point. Level 2 adds them. You can also
run Level 2 and opt out of single controls:

```hcl
cis_profile_level = 2
disabled_controls = ["3.1.3", "4.9"]   # no Macie, no S3 read data events
```
