# S3 secure bucket module

Building block used for every bucket in this project, so the storage controls
are implemented in one place.

| ID | What the module does |
| --- | --- |
| 3.1.1 | Bucket policy denies requests without TLS and TLS versions below the configured minimum. |
| 3.1.4 | All four bucket-level Block Public Access settings are on. |
| 3.1.5 | Default encryption is declared explicitly: SSE-KMS when `kms_key_arn` is set, otherwise SSE-S3. |
| 4.4 | Server access logging to `access_log_bucket` when one is given. |

It also enforces bucket-owner object ownership (ACLs disabled), versioning and
a retention lifecycle rule.

## Usage

```hcl
module "bucket" {
  source = "./modules/s3-secure-bucket"

  bucket_name       = "acme-reports-123456789012-eu-west-1"
  region            = "eu-west-1"
  kms_key_arn       = aws_kms_key.this.arn
  access_log_bucket = "acme-access-logs-123456789012-eu-west-1"
}
```

<!-- BEGIN_TF_DOCS -->


## Resources

| Name | Type |
|------|------|
| [aws_s3_bucket.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket) | resource |
| [aws_s3_bucket_lifecycle_configuration.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket_lifecycle_configuration) | resource |
| [aws_s3_bucket_logging.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket_logging) | resource |
| [aws_s3_bucket_ownership_controls.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket_ownership_controls) | resource |
| [aws_s3_bucket_policy.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket_policy) | resource |
| [aws_s3_bucket_public_access_block.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket_public_access_block) | resource |
| [aws_s3_bucket_server_side_encryption_configuration.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket_server_side_encryption_configuration) | resource |
| [aws_s3_bucket_versioning.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket_versioning) | resource |

## Inputs

| Name | Description | Type | Default | Required |
|------|-------------|------|---------|:--------:|
| bucket\_name | Globally unique bucket name. | `string` | n/a | yes |
| region | Region in which the bucket is created. | `string` | n/a | yes |
| access\_log\_bucket | Name of the bucket that receives server access logs. Null disables access logging. (CIS 4.4) | `string` | `null` | no |
| block\_public\_access | Enable all four bucket-level Block Public Access settings. (CIS 3.1.4) | `bool` | `true` | no |
| enforce\_tls | Deny every request that is not sent over TLS. (CIS 3.1.1) | `bool` | `true` | no |
| expiration\_days | Days after which current object versions expire. 0 keeps objects forever. | `number` | `0` | no |
| force\_destroy | Allow Terraform to delete the bucket even when it still contains objects. Keep false outside of test environments. | `bool` | `false` | no |
| kms\_key\_arn | KMS key for SSE-KMS default encryption. When null the bucket uses SSE-S3 (AES256). (CIS 3.1.5) | `string` | `null` | no |
| minimum\_tls\_version | Minimum TLS version accepted by the bucket policy. | `string` | `"1.2"` | no |
| noncurrent\_version\_expiration\_days | Days after which noncurrent object versions expire. 0 keeps them forever. | `number` | `90` | no |
| partition | AWS partition of the bucket ARN. | `string` | `"aws"` | no |
| policy\_statements | Additional IAM policy statements (list of JSON-style statement objects) appended to the bucket policy. | `any` | `[]` | no |
| tags | Tags applied to the bucket. | `map(string)` | `{}` | no |
| transition\_days | Days after which objects move to transition\_storage\_class. 0 keeps them in S3 Standard. Lowers the cost of long-lived logs. | `number` | `0` | no |
| transition\_storage\_class | Storage class objects move to after transition\_days. | `string` | `"GLACIER_IR"` | no |
| versioning\_enabled | Enable object versioning. | `bool` | `true` | no |

## Outputs

| Name | Description |
|------|-------------|
| arn | Bucket ARN. |
| name | Bucket name. |
| policy\_json | Rendered bucket policy (null when the bucket has no policy). |
<!-- END_TF_DOCS -->
