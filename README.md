# CIS AWS Foundations Benchmark v7.1.0 in Terraform

[![ci](https://github.com/Elvis2131/AWS-Security/actions/workflows/ci.yml/badge.svg)](https://github.com/Elvis2131/AWS-Security/actions/workflows/ci.yml)

Terraform that applies the [CIS Amazon Web Services Foundations Benchmark v7.1.0](https://www.cisecurity.org/benchmark/amazon_web_services)
to an AWS account. It is split into one module per service area, and every
control can be switched on or off.

The benchmark has 94 recommendations. This project handles them in three ways:

| Status | Controls | What happens |
| --- | --- | --- |
| Enforced | 50 | Terraform configures the setting (CloudTrail, password policy, alarms, EBS encryption, Bedrock logging, ...). |
| Detected | 20 | An AWS Config managed rule reports non-compliant resources (root MFA, unused credentials, public RDS instances, open admin ports, ...). |
| Manual | 24 | Process, design or per-workload decisions that code cannot make for you. Each one is listed with what to do. |

The full list, control by control, is in [docs/CONTROLS.md](docs/CONTROLS.md).

## Quick start

Requirements: Terraform 1.9 or newer, AWS provider 6.x, and credentials for
the account you want to harden.

This repository is a Terraform module. Call it from your own configuration,
which supplies the `aws` provider and the backend:

```hcl
provider "aws" {
  region = "eu-west-1"
}

module "cis" {
  source  = "<terrakube-host>/<organization>/cis-foundations/aws"
  version = "1.0.0"

  home_region       = "eu-west-1"
  cis_profile_level = 1

  iam = {
    security_contact = {
      name  = "Security Operations"
      title = "Security Operations Centre"
      email = "security@example.com"
      phone = "+44 20 7946 0000"
    }
  }

  monitoring = {
    alarm_subscriptions = [{ protocol = "email", endpoint = "security-alerts@example.com" }]
  }
}
```

Without a registry, use the git address instead:
`source = "git::https://github.com/Elvis2131/AWS-Security.git?ref=v1.0.0"`.

Two runnable examples are included. [examples/minimal](examples/minimal)
applies CIS Level 1 in one region. [examples/complete](examples/complete)
shows every option: Level 2, several regions, per-VPC controls, AWS
Organizations guardrails, the Amazon Bedrock controls and FinOps.

```bash
cd examples/minimal
terraform init
terraform plan    # review before applying
```

## Publishing to Terrakube

Terrakube's private registry reads a module straight from its git repository
and turns every semantic version tag into a module version.

1. In Terrakube, open **Registry**, choose **Publish module**, pick the VCS
   connection and enter this repository's URL. Use a module name such as
   `cis-foundations` and the provider `aws`.
2. Tag a release (see [Releasing](#releasing)). Terrakube polls tags every
   few minutes; `v1.0.0` and `1.0.0` both publish as version `1.0.0`.
3. Consume it with the `source` shown above. For `terraform` on a
   workstation, run `terraform login <terrakube-host>` first.

Each service module is also published as a submodule, because Terrakube scans
the `modules/` folder:

```hcl
module "logging" {
  source  = "<terrakube-host>/<organization>/cis-foundations/aws//modules/logging"
  version = "1.0.0"

  context = {
    account_id  = "123456789012"
    home_region = "eu-west-1"
    regions     = ["eu-west-1"]
  }
}
```

## Releasing

Versions follow [Semantic Versioning](https://semver.org) and are recorded in
[CHANGELOG.md](CHANGELOG.md).

```bash
# 1. Add a "## [1.1.0] - <date>" section to CHANGELOG.md and commit it
make test                      # 2. everything must pass
make release VERSION=1.1.0     # 3. creates the annotated tag v1.1.0
git push origin v1.1.0         # 4. publishes it
```

Pushing the tag also creates a GitHub release with the changelog section as
its notes. Bump the major version when an input, output or resource address
changes in a way that breaks callers.

After an apply, three outputs show where you stand:

```bash
terraform output compliance_summary   # controls per status
terraform output control_status       # every control and its status
terraform output manual_controls      # what still needs a human
```

## Switching features on and off

There are three switches, from coarse to fine. They combine.

**1. Profile level.** Level 1 is the essential baseline. Level 2 adds
defence-in-depth controls such as KMS encryption of the trail, AWS Config,
VPC flow logs and Security Hub.

```hcl
cis_profile_level = 1   # default is 2
```

**2. Whole modules.**

```hcl
enabled_modules = {
  networking       = false
  machine_learning = true    # off by default
  organizations    = true    # off by default, management account only
}
```

**3. Individual controls**, by their benchmark ID.

```hcl
disabled_controls = ["4.3", "5.1"]   # e.g. AWS Config is managed by Control Tower
```

Unknown IDs and manual controls are rejected at plan time, so a typo cannot
silently leave a control on.

## Modules

| Module | Benchmark section | What it deploys |
| --- | --- | --- |
| [iam](modules/iam) | 2 | Security contact, password policy, support role, IAM Access Analyzer |
| [organizations](modules/organizations) | 2.1 | Centralized root access, guardrail SCP, delegated administrators |
| [storage](modules/storage) | 3 | Account-level S3 Block Public Access, Macie, compliant buckets |
| [logging](modules/logging) | 4, 7.4.1 | KMS keys, multi-region CloudTrail, AWS Config, VPC flow logs |
| [monitoring](modules/monitoring) | 5.1 - 5.15 | Metric filters, alarms, SNS topic |
| [networking](modules/networking) | 6 | Default security group lockdown, gateway VPC endpoints |
| [compute](modules/compute) | 6 | EBS encryption by default, IMDSv2 defaults |
| [security](modules/security) | 5.16 and detection | Security Hub, AWS Config detective rules |
| [machine_learning](modules/machine_learning) | 7 | Bedrock invocation logging, guardrail, VPC endpoints, approved-model SCP |
| [finops](modules/finops) | not in the benchmark | Budgets, cost anomaly detection, cost allocation tags, Compute Optimizer |
| [s3-secure-bucket](modules/s3-secure-bucket) | building block | The one definition of a compliant bucket, used by every module |

Each module has its own README with its controls, inputs and outputs, and can
be used on its own.

```mermaid
flowchart LR
  catalog[controls.yaml] --> root[root module]
  vars[profile level, module switches, disabled controls] --> root
  root -->|context.controls| iam & organizations & storage & logging & monitoring & networking & compute & security & machine_learning
  logging -->|KMS keys, access-log bucket| storage
  logging -->|CloudTrail log group, KMS key| monitoring
  logging -->|KMS keys| machine_learning
  logging -.->|Config recorder first| security
```

## Regions and VPCs

Many controls say "in all regions". Regional resources are created in every
region listed in `regions`; singletons (the trail, audit buckets, alarms) live
in `home_region`. List every region that is enabled in the account.

```hcl
home_region = "eu-west-1"
regions     = ["eu-west-1", "eu-west-2", "us-east-1"]
```

Controls that apply to a VPC (flow logs, default security group, VPC
endpoints) are applied to the VPCs you list in `vpcs`. VPCs you do not list
are still covered by the AWS Config detective rules.

```hcl
vpcs = {
  app = {
    vpc_id          = "vpc-0123456789abcdef0"
    region          = "eu-west-1"
    route_table_ids = ["rtb-0123456789abcdef0"]          # gateway endpoints (6.8)
    subnet_ids      = ["subnet-0123456789abcdef0"]       # Bedrock endpoints (7.5.1)
    cidr_blocks     = ["10.0.0.0/16"]                    # who may reach those endpoints
  }
}
```

## FinOps

Cost governance is opt-in and separate from the benchmark controls:

```hcl
enabled_modules = { finops = true }

finops = {
  monthly_budget_usd  = 2000
  notification_emails = ["finops@example.com"]
}
```

This adds a monthly budget with alerts, cost anomaly reports and Compute
Optimizer enrollment. Audit logs can be archived to cheaper storage with
`logging.s3_log_transition_days`. [docs/FINOPS.md](docs/FINOPS.md) lists the
options and explains which baseline controls cost money and how to trim them.

## Before you apply

- **Existing account-level settings.** An account has one password policy, one
  S3 public access block, one AWS Config recorder per region and one Security
  Hub subscription per region. If one already exists, either `terraform import`
  it or switch the control off (for example `disabled_controls = ["4.3"]` under
  AWS Control Tower).
- **Default security groups (6.5).** Every rule is removed from the default
  security group of each listed VPC. Move resources out of those groups first.
- **Organizations module.** Apply it from the management account, and attach
  the guardrail SCP to a test OU before attaching it to the root. The
  approved-model SCP (7.1.4) uses `NotResource`, which needs the full IAM
  policy language support in SCPs.
- **Cost.** KMS keys (one per region), AWS Config, Security Hub, Macie,
  CloudTrail data events and interface endpoints are billed. See
  [docs/FINOPS.md](docs/FINOPS.md).
- **Security Hub standard.** Security Hub is subscribed to the CIS standard
  version set in `security.securityhub_standards`. Raise it when Security Hub
  offers a newer benchmark version in your regions.

## How the code stays DRY

- **One catalog.** [controls.yaml](controls.yaml) lists every control once. The
  toggles, the `control_status` output, the generated docs and the contract
  tests all read it.
- **One context.** Every module receives the same `context` object. Its
  definition and validation live in
  [modules/_shared/context.tf](modules/_shared/context.tf). The same goes for
  the control-toggle logic, provider pins and the `vpcs` variable. `make sync`
  copies those files into each module, and the contract test fails if a copy
  differs, so there is still only one place to edit.
- **One place for defaults and validation.** Root variables are optional
  pass-throughs; each default and validation rule is declared on the module
  variable only.
- **One bucket definition.** All buckets come from `s3-secure-bucket`.
- **Data, not repetition.** The 15 alarms and 25 AWS Config rules are maps
  iterated with `for_each`. Regions are iterated with the provider's
  per-resource `region` argument, so there are no provider aliases.

The shared files are generated copies rather than symlinks because module
registries package the repository as an archive, where symlinks are not
reliable. Never edit a file that starts with `# GENERATED COPY`.

## Testing

```bash
make test       # everything that runs without AWS access
make test-all   # adds the plan-based BDD scenarios (read-only AWS access)
```

| Layer | Tool | What it proves |
| --- | --- | --- |
| Unit | `terraform test` with a mocked provider | Each control sets the benchmark's value, each toggle works, bad input is rejected |
| Contract | `scripts/check_catalog.py` | Catalog, modules and tests agree; every implemented control has a test |
| BDD | `terraform-compliance` | Plain-language scenarios hold against a real plan |
| Static analysis | `tflint`, `checkov`, `trivy` | Lint and security misconfiguration scanning |
| Docs | `scripts/gen_docs.py --check`, `terraform-docs` | Generated documentation matches the code |

Details are in [docs/TESTING.md](docs/TESTING.md).

## Repository layout

```text
controls.yaml         control catalog (single source of truth)
CHANGELOG.md          release history
main.tf               wires the modules together
variables.tf          toggles, context and per-module settings
locals.tf             control selection and compliance view
outputs.tf            compliance outputs and commonly needed ARNs/names
modules/              one module per service area, plus shared files
examples/             runnable configurations that call the module
tests/                unit tests (*.tftest.hcl), mocks and BDD features
scripts/              contract check, shared-file sync and docs generator
docs/                 control matrix, FinOps guide and testing guide
```

The benchmark PDF itself is git-ignored: the CIS terms of use do not allow
redistributing it.

<!-- BEGIN_TF_DOCS -->
## Modules

| Name | Source | Version |
|------|--------|---------|
| compute | ./modules/compute | n/a |
| finops | ./modules/finops | n/a |
| iam | ./modules/iam | n/a |
| logging | ./modules/logging | n/a |
| machine\_learning | ./modules/machine_learning | n/a |
| monitoring | ./modules/monitoring | n/a |
| networking | ./modules/networking | n/a |
| organizations | ./modules/organizations | n/a |
| security | ./modules/security | n/a |
| storage | ./modules/storage | n/a |

## Resources

| Name | Type |
|------|------|

## Inputs

| Name | Description | Type | Default | Required |
|------|-------------|------|---------|:--------:|
| home\_region | Region hosting singleton resources: the CloudTrail trail, audit buckets, alarms and SNS topic. | `string` | n/a | yes |
| cis\_profile\_level | CIS profile to apply. 1 = essential controls only, 2 = Level 1 plus defence-in-depth controls. | `number` | `2` | no |
| compute | Settings for modules/compute (CIS 6.1.1, 6.7). | <pre>object({<br>    imds_hop_limit           = optional(number)<br>    ebs_default_kms_key_arns = optional(map(string))<br>  })</pre> | `{}` | no |
| disabled\_controls | CIS control IDs to switch off individually, e.g. ["4.3", "5.1"]. See docs/CONTROLS.md for every ID. | `set(string)` | `[]` | no |
| enabled\_modules | Switch whole service modules on or off.<br><br>organizations, machine\_learning and finops are off by default: the first<br>must run in the AWS Organizations management account, the second only<br>matters for accounts that use Amazon Bedrock, and the third (cost<br>governance, not part of the benchmark) needs a budget and recipients. | <pre>object({<br>    iam              = optional(bool, true)<br>    organizations    = optional(bool, false)<br>    storage          = optional(bool, true)<br>    logging          = optional(bool, true)<br>    monitoring       = optional(bool, true)<br>    networking       = optional(bool, true)<br>    compute          = optional(bool, true)<br>    security         = optional(bool, true)<br>    machine_learning = optional(bool, false)<br>    finops           = optional(bool, false)<br>  })</pre> | `{}` | no |
| finops | Settings for modules/finops (cost governance; not part of the CIS benchmark). Only used when enabled\_modules.finops is true. | <pre>object({<br>    features = optional(object({<br>      budgets              = optional(bool, true)<br>      anomaly_detection    = optional(bool, true)<br>      compute_optimizer    = optional(bool, true)<br>      cost_allocation_tags = optional(bool, true)<br>    }))<br>    notification_emails = optional(list(string))<br>    monthly_budget_usd  = optional(number)<br>    budget_alerts = optional(list(object({<br>      threshold_percent = number<br>      type              = string<br>    })))<br>    service_budgets_usd      = optional(map(number))<br>    anomaly_threshold_usd    = optional(number)<br>    anomaly_frequency        = optional(string)<br>    cost_allocation_tag_keys = optional(list(string))<br>  })</pre> | `{}` | no |
| iam | Settings for modules/iam (CIS 2.x). | <pre>object({<br>    security_contact = optional(object({<br>      name  = string<br>      title = string<br>      email = string<br>      phone = string<br>    }))<br>    password_minimum_length         = optional(number)<br>    password_reuse_prevention       = optional(number)<br>    password_max_age_days           = optional(number)<br>    support_role_name               = optional(string)<br>    support_role_trusted_principals = optional(list(string))<br>    access_analyzer_type            = optional(string)<br>  })</pre> | `{}` | no |
| logging | Settings for modules/logging (CIS 4.x and 7.4.1). | <pre>object({<br>    log_retention_days                = optional(number)<br>    s3_log_expiration_days            = optional(number)<br>    s3_log_transition_days            = optional(number)<br>    s3_log_transition_storage_class   = optional(string)<br>    force_destroy_buckets             = optional(bool)<br>    is_organization_trail             = optional(bool)<br>    s3_data_event_bucket_arns         = optional(list(string))<br>    bedrock_data_event_resource_types = optional(list(string))<br>    config_snapshot_frequency         = optional(string)<br>    flow_log_traffic_type             = optional(string)<br>  })</pre> | `{}` | no |
| machine\_learning | Settings for modules/machine\_learning (CIS 7.x, Amazon Bedrock). Only used when enabled\_modules.machine\_learning is true. | <pre>object({<br>    log_retention_days = optional(number)<br>    logged_modalities = optional(object({<br>      text      = optional(bool, true)<br>      image     = optional(bool, true)<br>      embedding = optional(bool, true)<br>      video     = optional(bool, true)<br>    }))<br>    log_data_identifiers            = optional(list(string))<br>    guardrail_filter_strengths      = optional(map(string))<br>    guardrail_blocked_message       = optional(string)<br>    guardrail_pii_entities          = optional(map(string))<br>    guardrail_grounding_threshold   = optional(number)<br>    guardrail_relevance_threshold   = optional(number)<br>    approved_model_arns             = optional(list(string))<br>    scp_target_ids                  = optional(list(string))<br>    endpoint_actions                = optional(map(list(string)))<br>    endpoint_allowed_principal_arns = optional(list(string))<br>  })</pre> | `{}` | no |
| monitoring | Settings for modules/monitoring (CIS 5.1-5.15). Set cloudtrail\_log\_group\_name to monitor a trail that is not managed here. | <pre>object({<br>    cloudtrail_log_group_name = optional(string)<br>    alarm_subscriptions = optional(list(object({<br>      protocol = string<br>      endpoint = string<br>    })))<br>    existing_sns_topic_arn = optional(string)<br>    metric_namespace       = optional(string)<br>    alarm_period_seconds   = optional(number)<br>    alarm_thresholds       = optional(map(number))<br>    sso_in_use             = optional(bool)<br>  })</pre> | `{}` | no |
| name\_prefix | Prefix for every resource name. | `string` | `"cis"` | no |
| networking | Settings for modules/networking (CIS 6.5, 6.8). | <pre>object({<br>    gateway_endpoint_services = optional(list(string))<br>  })</pre> | `{}` | no |
| organizations | Settings for modules/organizations (CIS 2.1.x). Only used when enabled\_modules.organizations is true. | <pre>object({<br>    centralized_root_features       = optional(list(string))<br>    guardrail_target_ids            = optional(list(string))<br>    guardrail_exempt_principal_arns = optional(list(string))<br>    guardrail_allowed_regions       = optional(list(string))<br>    guardrail_deny_root_user        = optional(bool)<br>    delegated_administrators        = optional(map(string))<br>  })</pre> | `{}` | no |
| regions | Every region in which regional controls are applied (must include home\_region). Defaults to home\_region only. List every region enabled in the account to meet the benchmark's "all regions" controls. | `list(string)` | `null` | no |
| security | Settings for modules/security (CIS 5.16 and the AWS Config detective rules). | <pre>object({<br>    config_rules_enabled                 = optional(bool)<br>    securityhub_standards                = optional(list(string))<br>    securityhub_enable_default_standards = optional(bool)<br>    max_unused_credential_days           = optional(number)<br>    max_access_key_age_days              = optional(number)<br>    additional_admin_ports               = optional(list(number))<br>  })</pre> | `{}` | no |
| storage | Settings for modules/storage (CIS 3.x). | <pre>object({<br>    macie_finding_publishing_frequency = optional(string)<br>    buckets = optional(map(object({<br>      region          = optional(string)<br>      versioning      = optional(bool, true)<br>      expiration_days = optional(number, 0)<br>    })))<br>  })</pre> | `{}` | no |
| tags | Tags applied to every taggable resource. | `map(string)` | `{}` | no |
| vpcs | VPCs that receive per-VPC controls, keyed by a short stable name:<br>flow logs (4.7), default security group lockdown (6.5), gateway endpoints<br>(6.8, needs route\_table\_ids) and Bedrock interface endpoints (7.5.1, needs<br>subnet\_ids and cidr\_blocks). Validation rules live in modules/\_shared/vpcs.tf. | <pre>map(object({<br>    vpc_id          = string<br>    region          = string<br>    cidr_blocks     = optional(list(string), [])<br>    subnet_ids      = optional(list(string), [])<br>    route_table_ids = optional(list(string), [])<br>  }))</pre> | `{}` | no |

## Outputs

| Name | Description |
|------|-------------|
| access\_analyzer\_arns | Map of region => IAM External Access Analyzer ARN. |
| alarm\_arns | Map of CIS control ID => CloudWatch alarm ARN. |
| alarm\_sns\_topic\_arn | SNS topic receiving the CIS section 5 alarms. |
| audit\_bucket\_names | Names of the audit buckets (CloudTrail, AWS Config, S3 access logs). |
| bedrock\_guardrails | Map of region => baseline Bedrock guardrail ARN and version, for workloads to attach. |
| bedrock\_invocation\_log\_group\_names | Map of region => Bedrock model invocation log group. |
| budget\_names | Names of the AWS Budgets managed by the finops module. |
| cloudtrail\_arn | ARN of the multi-region CloudTrail trail. |
| cloudtrail\_log\_group\_name | CloudWatch log group receiving CloudTrail events. |
| compliance\_summary | Number of controls per status. |
| config\_rule\_names | Map of "<region>/<rule>" => AWS Config rule name. |
| control\_status | Every benchmark control with its status in this deployment: enforced, detected, manual, disabled, out-of-profile or module-disabled. |
| cost\_anomaly\_monitor\_arn | ARN of the Cost Anomaly Detection monitor. |
| finops\_features | FinOps features and whether each one is deployed. |
| flow\_log\_ids | Map of VPC name => flow log ID. |
| kms\_key\_arns | Map of region => ARN of the audit-log CMK. |
| manual\_controls | Controls that Terraform cannot implement and that need a documented process (see docs/CONTROLS.md). |
| securityhub\_regions | Regions in which AWS Security Hub is enabled. |
| storage\_bucket\_names | Map of bucket key => name for the buckets requested through storage.buckets. |
| support\_role\_arn | ARN of the AWS Support role (CIS 2.15). |
<!-- END_TF_DOCS -->
