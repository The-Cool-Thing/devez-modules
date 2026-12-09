# ecr-repo

Creates one ECR repository to hold the container images for one function, in one environment.

[← Back to repo README](../../../README.md) · [Module code](../../../modules/ecr-repo)

## Why this module exists

Our Lambdas run from container images, not zip files. A Lambda can't be created until its image is in ECR, so the repo has to exist first. That's why this is its own module and runs before `lambda-route`.

## What it creates

| Resource | Purpose |
|---|---|
| `aws_ecr_repository` | The repo CI pushes images to |
| `aws_ecr_lifecycle_policy` | Deletes old images automatically |
| `aws_ecr_repository_policy` | Lets Lambda pull images, only for this app/env's functions (`{app}-{env}-*`) |

## Inputs

| Name | Type | Default | Description |
|---|---|---|---|
| `app` | string | required | App name. 2–20 chars, lowercase, digits, dashes |
| `env` | string | required | `dev` or `prd` |
| `name` | string | required | Image name, usually the function name |
| `keep_last` | number | `30` | How many images to keep |
| `force_delete` | bool | `false` | Allow deleting the repo while it still has images |
| `tags` | map(string) | `{}` | Extra tags |

## Outputs

| Name | Used by |
|---|---|
| `repository_name` | Logs, debugging |
| `repository_url` | CI, to push images |
| `repository_arn` | IAM policies (e.g. letting CI push) |

## Design decisions

**Repo name is `{app}/{env}/{name}`.**
Each environment gets its own repo, so a `dev` push can never touch `prd`. If `prd` later moves to a separate AWS account, nothing changes in this naming.

**Tags are immutable.**
Once `v1` or `a1b2c3d` is pushed, that tag can't be overwritten. A tag always means one exact build, which makes deploys and rollbacks predictable. CI should tag images with the git commit SHA.

**Scan on push is on.**
ECR checks each new image for known vulnerabilities. Results show in the ECR console. It doesn't block the push.

**Encryption is AES256 (AWS-managed), not KMS.**
It's free and needs no key management. Switch to KMS only if a customer requires their own key.

**Two cleanup rules:**
1. Untagged images are deleted after 7 days. These are leftovers from failed or replaced builds.
2. Only the last `keep_last` images are kept.

**Lambda's permission to pull is written into the repo (since v0.9.0).**
To run an image, Lambda needs a policy on the ECR repo allowing it to pull. AWS adds one silently, but only when someone allowed to change repo policies (like an admin) points a Lambda at the repo. Our CI role deliberately can't change repo policies, so a function created from the placeholder and then deployed by CI failed with "Lambda does not have permission to access the ECR image". The module now writes the policy itself, scoped to `arn:aws:lambda:<region>:<account>:function:{app}-{env}-*`, so it works no matter who creates the function.

**`force_delete` is on only for `dev`.**
In `dev` you can tear everything down freely. In `prd` the repo can't be deleted by accident while it still has images.

## Gotchas

- **Don't set `keep_last` too low.** If a Lambda's current image gets deleted by the cleanup rule, the Lambda breaks. Keep it above how many versions back you'd ever roll back.
- **"Lambda does not have permission to access the ECR image"** in CI: the repo policy is missing. Use v0.9.0 or later and `tofu apply`.
- **You can't push the same tag twice.** That's on purpose. Use a new tag (commit SHA) for every build.

## Example

```hcl
module "ecr" {
  source   = "git::https://github.com/The-Cool-Thing/devez-modules.git//modules/ecr-repo?ref=v0.9.0"
  for_each = local.cfg.functions

  app          = local.cfg.app
  env          = local.cfg.env
  name         = each.value.image
  force_delete = local.cfg.env == "dev"
}
```

Result for app `sandbox`, env `dev`, function `hello`: a repo called `sandbox/dev/hello`.
