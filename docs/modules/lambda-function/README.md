# lambda-function

Creates one Lambda that runs a container image from ECR, with its own IAM role, log group and a `live` alias. It does **not** create a route. The `api` module does that.

[← Back to repo README](../../../README.md) · [Module code](../../../modules/lambda-function)

## Why this module exists

ECR stores the image, but nothing runs it. This module creates the thing that runs it, and sets up permissions, logs and a stable pointer (`live`) that the API can call.

## Before you use it

The account needs the **placeholder image** (set up once per account, see [placeholder](../placeholder/README.md)). New Lambdas are created from it, so you never push an image by hand before `tofu apply`. CI swaps in the real code on the first deploy.

## What it creates

| Resource | Name | Purpose |
|---|---|---|
| Log group | `/aws/lambda/{app}-{env}-{name}` | Function logs. 14 days in dev, 90 in prd |
| IAM role | `{app}-{env}-{name}-role` | What the function is allowed to do |
| IAM policy | `least-privilege` | Write own logs, read own secrets. Nothing else |
| Lambda | `{app}-{env}-{name}` | Runs the image |
| Alias | `live` | The pointer API Gateway calls |

## Inputs

| Name | Type | Default | Description |
|---|---|---|---|
| `app` | string | required | App name |
| `env` | string | required | `dev` or `prd` |
| `name` | string | required | Function name from `devez.yaml` |
| `initial_image_uri` | string | required | Image the Lambda is **created** with. Usually `module.placeholder.image_uri`. Ignored after creation |
| `architecture` | string | `arm64` | Must match the image build |
| `memory` | number | `256` | MB |
| `timeout` | number | `10` | Seconds |
| `reserved_concurrency` | number | `null` | Guaranteed concurrency. Use for `prd` |
| `env_vars` | map(string) | `{}` | Plain variables |
| `log_retention_days` | number | `null` | `null` = 14 (dev) / 90 (prd) |
| `tags` | map(string) | `{}` | Extra tags |

## Outputs

| Name | Used by |
|---|---|
| `function_name` | CI deploys, `aws lambda invoke` |
| `alias_arn` | `api` module (invoke permission) |
| `alias_invoke_arn` | `api` module (route integration) |
| `role_arn` | Debugging |
| `log_group_name` | Reading logs |
| `secrets_path` | Where to put this function's secrets |

## Environment variables it always sets

| Variable | Example | Why |
|---|---|---|
| `DEVEZ_APP` | `sandbox` | Code knows which app it's in |
| `DEVEZ_ENV` | `dev` | Code knows its environment |
| `DEVEZ_SECRETS_PATH` | `/sandbox/dev/hello` | Code knows where to read its secrets |

## Design decisions

**Who owns the code: CI, not Terraform.**
The Lambda is created from `initial_image_uri` (the placeholder). After that, `image_uri` is ignored by Terraform. CI deploys the real code, pinned by digest (`repo@sha256:...`). Running `tofu apply` never rolls code back to the placeholder.

**Why a placeholder, not "latest image in the repo".**
Until v0.7, the module looked up the newest image in the function's own ECR repo. A brand-new function had none, so you had to push an image by hand and apply twice. Starting from a shared placeholder makes one `tofu apply` enough. The endpoint answers 503 "waiting for first deploy" until CI ships the real code.

**`publish = true` and the `live` alias.**
Every code or config change creates a numbered version (1, 2, 3...). `live` points at one of them. Deploying means moving `live` forward; rolling back means moving it back. API Gateway always calls `live`, so it never needs to change.

**Least-privilege role.**
The function can write to its own log group and read SSM parameters under its own path. It can't read another function's secrets or touch anything else.

**Log group created by Terraform.**
If Lambda created it, logs would be kept forever and cost money. Creating it first lets us set retention.

**`arm64` by default.**
Graviton is cheaper per request than x86. The image must be built with `--platform linux/arm64`.

## Upgrading from v0.2.0

1. Set up the placeholder in the account (once).
2. In your `module "lambda"` block: remove `ecr_repository_name`, add `initial_image_uri = module.placeholder.image_uri`, set `?ref=v0.8.0`.
3. `tofu init` and `tofu plan`: existing Lambdas show **no changes**, because the image is ignored after creation.

## Gotchas

- **Placeholder not pushed → apply fails** with an image-not-found error. Push it once per account (see placeholder docs).
- **New function returns 503** until its first CI deploy. That's the placeholder, by design.
- **Changing `architecture`** without rebuilding the image breaks the function.
- **Secrets:** set values with `aws ssm put-parameter --type SecureString --name {secrets_path}/<name> ...`. Never through Terraform.

## Example

```hcl
module "lambda" {
  source   = "git::https://github.com/The-Cool-Thing/devez-modules.git//modules/lambda-function?ref=v0.8.0"
  for_each = local.cfg.functions

  app                 = local.cfg.app
  env                 = local.cfg.env
  name                = each.key
  initial_image_uri   = module.placeholder.image_uri
  memory              = try(each.value.memory, 256)
  timeout             = try(each.value.timeout, 10)
}
```

Test it without the API:

```bash
aws lambda invoke --function-name sandbox-dev-hello --qualifier live \
  --payload '{"httpMethod":"GET","path":"/hello"}' \
  --cli-binary-format raw-in-base64-out out.json && cat out.json
```
