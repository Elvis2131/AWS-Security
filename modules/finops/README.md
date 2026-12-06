# FinOps module

Cost visibility and guard rails for the account. It is not part of the CIS
benchmark, so its features are switched with `features` instead of control
IDs. See [docs/FINOPS.md](../../docs/FINOPS.md) for the wider cost guidance.

| Feature | What the module does |
| --- | --- |
| `budgets` | A monthly account budget, optional per-service budgets, and email alerts on actual and forecasted spend. |
| `anomaly_detection` | A Cost Anomaly Detection monitor across all services, with email reports above a USD threshold. |
| `cost_allocation_tags` | Activates the listed tag keys so spend can be grouped by owner, environment and so on. |
| `compute_optimizer` | Enrolls the account in Compute Optimizer for right-sizing recommendations. |

## Usage

```hcl
module "finops" {
  source = "./modules/finops"

  context = {
    account_id  = "123456789012"
    home_region = "eu-west-1"
    regions     = ["eu-west-1"]
  }

  monthly_budget_usd  = 2000
  notification_emails = ["finops@example.com"]
  service_budgets_usd = { "Amazon Bedrock" = 250 }

  features = {
    compute_optimizer = false # optional: every feature is on by default
  }
}
```

<!-- BEGIN_TF_DOCS -->


## Resources

| Name | Type |
|------|------|
| [aws_budgets_budget.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/budgets_budget) | resource |
| [aws_ce_anomaly_monitor.services](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/ce_anomaly_monitor) | resource |
| [aws_ce_anomaly_subscription.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/ce_anomaly_subscription) | resource |
| [aws_ce_cost_allocation_tag.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/ce_cost_allocation_tag) | resource |
| [aws_computeoptimizer_enrollment_status.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/computeoptimizer_enrollment_status) | resource |

## Inputs

| Name | Description | Type | Default | Required |
|------|-------------|------|---------|:--------:|
| context | Deployment context shared by every module.<br><br>- name\_prefix: prefix for every resource name.<br>- account\_id:  12-digit ID of the account being hardened.<br>- partition:   AWS partition (aws, aws-cn, aws-us-gov).<br>- home\_region: region that hosts global/singleton resources (trail, buckets, SNS topic).<br>- regions:     every region in which regional controls are applied.<br>- controls:    map of CIS control ID => enabled. A control that is absent from the map is enabled.<br>- tags:        tags applied to every taggable resource. | <pre>object({<br>    name_prefix = optional(string, "cis")<br>    account_id  = string<br>    partition   = optional(string, "aws")<br>    home_region = string<br>    regions     = list(string)<br>    controls    = optional(map(bool), {})<br>    tags        = optional(map(string), {})<br>  })</pre> | n/a | yes |
| anomaly\_frequency | How often anomaly reports are emailed. | `string` | `"DAILY"` | no |
| anomaly\_threshold\_usd | Report a cost anomaly once its total impact reaches this many USD. | `number` | `100` | no |
| budget\_alerts | When to alert, as a percentage of each budget. ACTUAL compares money already spent; FORECASTED compares the projected month-end total. | <pre>list(object({<br>    threshold_percent = number<br>    type              = string<br>  }))</pre> | <pre>[<br>  {<br>    "threshold_percent": 80,<br>    "type": "ACTUAL"<br>  },<br>  {<br>    "threshold_percent": 100,<br>    "type": "ACTUAL"<br>  },<br>  {<br>    "threshold_percent": 100,<br>    "type": "FORECASTED"<br>  }<br>]</pre> | no |
| cost\_allocation\_tag\_keys | Tag keys to activate as cost allocation tags so spend can be grouped by them. A key must already have appeared on a billed resource, and activation must run in the management account of an organization. | `list(string)` | `[]` | no |
| features | Switch individual FinOps features on or off. | <pre>object({<br>    budgets              = optional(bool, true)<br>    anomaly_detection    = optional(bool, true)<br>    compute_optimizer    = optional(bool, true)<br>    cost_allocation_tags = optional(bool, true)<br>  })</pre> | `{}` | no |
| monthly\_budget\_usd | Monthly cost budget for the whole account, in USD. Null creates no account budget. | `number` | `null` | no |
| notification\_emails | Recipients of budget alerts and cost anomaly reports. Use a distribution list. AWS Budgets accepts at most 10. | `list(string)` | `[]` | no |
| service\_budgets\_usd | Optional monthly budgets per AWS service, keyed by the Cost Explorer service name, e.g. { "Amazon Bedrock" = 500 }. | `map(number)` | `{}` | no |

## Outputs

| Name | Description |
|------|-------------|
| anomaly\_monitor\_arn | ARN of the Cost Anomaly Detection monitor (null when the feature is off). |
| budget\_names | Names of the AWS Budgets created by this module. |
| cost\_allocation\_tag\_keys | Tag keys activated as cost allocation tags. |
| features | FinOps features and whether each one is deployed. |
<!-- END_TF_DOCS -->
