# placeholder

Creates the ECR repo for the **placeholder image**: the image every new Lambda starts with, until CI deploys the real code. One per AWS account.

[← Back to repo README](../../../README.md) · [Module code](../../../modules/placeholder) · [Image code](../../../images/placeholder)

## Why this module exists

AWS won't create an image-based Lambda until an image exists. Without a placeholder, adding a function meant:

1. `tofu apply` to create its ECR repo
2. build and push a first image by hand
3. `tofu apply` again to create the Lambda and route

With a placeholder, a new Lambda is created from this shared image instead, so **one** `tofu apply` creates everything. The first CI deploy then swaps in the real code. Terraform ignores the image after creation, so it never swaps the placeholder back.

## What the placeholder does

Answers every request with **503** and:

```json
{
  "status": "waiting_for_first_deploy",
  "message": "This endpoint is set up by devEZ. Push your code to deploy it.",
  "function": "sandbox-dev-tickets"
}
```

503 means "not ready yet", so nobody mistakes it for the real code. It also sends `retry-after: 60`.

## What it creates

| Resource | Name | Purpose |
|---|---|---|
| ECR repo | `devez/placeholder` | Holds the placeholder image |
| Lifecycle policy | – | Keeps the last 5 versions |
| Repository policy | – | Lets any Lambda in the account pull the placeholder (since v0.9.0) |

## Inputs

| Name | Type | Default | Description |
|---|---|---|---|
| `repository_name` | string | `devez/placeholder` | ECR repo name |
| `image_tag` | string | `v1` | Tag new Lambdas start from |
| `tags` | map(string) | `{}` | Extra tags |

## Outputs

| Name | Used by |
|---|---|
| `repository_url` | You, to push the image once |
| `image_uri` | `lambda-function`, as `initial_image_uri` |

## Setup: once per AWS account

The repo must exist before you can push to it, so the first time is two steps:

**1. Create the repo only:**

```bash
tofu apply -target=module.placeholder
```

**2. Build and push the image** (from `images/placeholder` in this repo):

```bash
ACCOUNT=$(aws sts get-caller-identity --query Account --output text)
REPO=$ACCOUNT.dkr.ecr.ap-south-1.amazonaws.com/devez/placeholder

aws ecr get-login-password --region ap-south-1 \
  | docker login --username AWS --password-stdin $ACCOUNT.dkr.ecr.ap-south-1.amazonaws.com

docker build --platform linux/arm64 --provenance=false -t $REPO:v1 images/placeholder
docker push $REPO:v1
```

After that, normal `tofu apply` works for every new function.

## Design decisions

**One per account, not per app or function.** It's the same image for everyone, so there's no point copying it around.

**Referenced by tag (`:v1`), not digest.** The tag is immutable, so `:v1` always means the same bytes. AWS resolves it when creating the Lambda.

**arm64.** Must match the `lambda-function` default. A placeholder built for x86 would fail on an arm64 Lambda.

**New placeholder version:** build and push `:v2`, then set `image_tag = "v2"`. Only Lambdas created after that use it. Existing ones are untouched.

## Gotchas

- **Forgot step 2?** `tofu apply` on a new function fails with an image-not-found error. Push the image and apply again.
- **Deleting the repo** doesn't break existing Lambdas that already moved to real code. It does break creating new ones.
- **Built on an Intel Mac?** Keep `--platform linux/arm64`. Without it the image won't run.

## Example

```hcl
module "placeholder" {
  source = "git::https://github.com/The-Cool-Thing/devez-modules.git//modules/placeholder?ref=v0.9.0"
}
```
