# Changelog

All notable changes to this module are recorded here. Versions follow
[Semantic Versioning](https://semver.org): a major version for breaking
changes to inputs, outputs or resource addresses, a minor version for new
features, a patch version for fixes.

## [1.0.0] - 2026-12-06

First release as a versioned module.

### Added

- CIS Amazon Web Services Foundations Benchmark v7.1.0: 50 controls enforced,
  20 detected through AWS Config managed rules, 24 documented as manual.
- Service modules: `iam`, `organizations`, `storage`, `logging`, `monitoring`,
  `networking`, `compute`, `security`, `machine_learning`, plus the
  `s3-secure-bucket` building block. Each can be used on its own.
- Toggles: `cis_profile_level`, `enabled_modules` and `disabled_controls`.
- Opt-in `finops` module: budgets, cost anomaly detection, cost allocation
  tags and Compute Optimizer enrollment. Audit-log archiving through
  `logging.s3_log_transition_days`.
- Compliance outputs: `control_status`, `compliance_summary`, `manual_controls`.

### Requirements

- Terraform 1.9 or newer and AWS provider 6.x.
- The calling configuration supplies the `aws` provider; the module does not
  configure one.
