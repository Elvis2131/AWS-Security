# Testing guide

The suite is layered so that most of it runs in seconds with no AWS access.

| Command | Needs AWS access | Runs |
| --- | --- | --- |
| `make test` | No | Format check, validate, tflint, contract check, unit tests, checkov, trivy, docs check |
| `make test-all` | Read-only | Everything above plus the BDD scenarios |
| `make unit` | No | Unit tests only |
| `make bdd` | Read-only | Plan the complete example and run the BDD scenarios |

Install the tools once:

```bash
brew install terraform tflint terraform-docs trivy
pip install -r requirements-dev.txt
make init
```

## Unit tests

Location: [tests/](../tests) (`*.tftest.hcl`), run with `terraform test`.

The AWS provider is mocked ([tests/mocks](../tests/mocks)), so no test talks to
AWS and nothing is created. There is one file per module plus
`toggles.tftest.hcl` for the root module. Each file covers three things:

1. **Defaults meet the benchmark.** For example the password policy is 14
   characters with 24 remembered passwords, the trail is multi-region with log
   validation, every guardrail filter is set.
2. **Toggles work.** Switching a control off removes exactly its resources.
3. **Bad input is rejected.** Each validation rule has a test that expects the
   failure, such as an 8-character password minimum or a guardrail filter set
   to `NONE`.

Run one file:

```bash
terraform test -filter=tests/unit_logging.tftest.hcl
```

Add a test by copying a `run` block. Assertions in module tests can read any
resource of that module; root tests can only read root outputs.

## Contract tests

`make contract` runs [scripts/check_catalog.py](../scripts/check_catalog.py). It
fails when:

- `controls.yaml` does not list exactly the 94 benchmark recommendations, or
  an entry is malformed;
- a module implements a control the catalog does not assign to it, or the
  reverse;
- a copy of a shared file (`context.tf`, `controls.tf`, `versions.tf`,
  `vpcs.tf`) differs from its source in `modules/_shared` (fix with
  `make sync`);
- an enforced or detected control is not referenced by any test.

## BDD scenarios

Location: [tests/bdd/features](../tests/bdd/features), one feature per
benchmark section plus one for FinOps, written in Gherkin and run with
[terraform-compliance](https://terraform-compliance.com).

```gherkin
Scenario: 4.2 CloudTrail log files are validated
  Given I have aws_cloudtrail defined
  Then it must contain enable_log_file_validation
  And its value must be true
```

They run against the plan of [examples/complete](../examples/complete).
`make bdd` creates that plan first. Planning is read-only: it calls AWS STS to
identify the account and creates nothing. The target fails if any scenario
fails or is skipped, because a skipped scenario means the resource it checks
is missing from the plan.

Scenarios can only check values known at plan time. Values that AWS assigns
during apply (ARNs, for example) are covered by the unit tests instead.

## Static analysis

- `tflint` with the Terraform and AWS rule sets ([.tflint.hcl](../.tflint.hcl)).
- `checkov` ([.checkov.yaml](../.checkov.yaml)) and `trivy`
  ([.trivyignore](../.trivyignore)). Every skipped check has a written
  justification next to it.

## Generated documentation

`make docs` regenerates [docs/CONTROLS.md](CONTROLS.md) and the module READMEs
from `controls.yaml` and the variable definitions. `make docs-check` fails
when they are out of date.

## Continuous integration

[.github/workflows/ci.yml](../.github/workflows/ci.yml) runs on every pull
request and on pushes to `main`, as separate jobs so each result is visible:
static checks, unit tests, and the security scan (checkov and trivy as their
own steps). The BDD job runs when the repository variable
`AWS_PLAN_ROLE_ARN` points to a read-only role in a sandbox account.
`pre-commit install` runs the fast checks before each commit.

## What is not covered

Nothing in this suite applies resources to a real account. Before rolling out
to production, apply to a sandbox account and review the Security Hub and AWS
Config results there.
