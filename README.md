# devez-modules

Reusable OpenTofu modules that devEZ uses to create AWS infrastructure for an app.

This repo is never deployed on its own. Each app's infra repo (for example `devez-sandbox-infra`) uses these modules, pinned to a version tag.

## How it fits together

```
devez-modules            ← this repo: the building blocks
   │  (pinned by tag, e.g. v0.1.0)
   ▼
<app>-infra repo         ← one per AWS account
   envs/dev/devez.yaml   ← what the app needs
   envs/prd/devez.yaml
   │  tofu apply
   ▼
AWS account              ← ECR, API Gateway, WAF, Lambda, ...
```

The app's code is **not** here or in the infra repo. It stays in the app owner's own repo. Their CI builds a container image and pushes it to the ECR repo these modules create.

## Repo layout

```
devez-modules/
  modules/      Terraform modules, one folder each
  schema/v1/    JSON schema for devez.yaml, split into one file per section
  examples/     Example devez.yaml + hello-lambda (template function)
  images/       Images devEZ itself ships (placeholder)
  docs/         Detailed docs, same folder layout as modules/
```

## Modules

| Module | What it creates | Status | Docs |
|---|---|---|---|
| `ecr-repo` | ECR repo for one function's container images | Ready (v0.1.0) | [docs/modules/ecr-repo](docs/modules/ecr-repo/README.md) |
| `lambda-function` | One Lambda, created from the placeholder image, with its IAM role, logs and `live` alias. No route | Ready (v0.8.0) | [docs/modules/lambda-function](docs/modules/lambda-function/README.md) |
| `api` | REST API Gateway with **all** routes, stage, throttling, WAF and invoke permissions | Ready (v0.6.0) | [docs/modules/api](docs/modules/api/README.md) |
| `ci-role` | Lets one GitHub repo deploy one app/env via OIDC. No stored AWS keys | Ready (v0.5.0) | [docs/modules/ci-role](docs/modules/ci-role/README.md) |
| `placeholder` | ECR repo for the placeholder image every new Lambda starts with. One per AWS account | Ready (v0.7.0) | [docs/modules/placeholder](docs/modules/placeholder/README.md) |

### Why `api` builds all routes

A REST API must be re-deployed every time a route changes. If each function added its own route, nothing would know when to re-deploy, and new routes wouldn't go live. So `lambda-function` only creates the Lambda, and `api` takes the full list of functions, builds every route as one OpenAPI spec, and re-deploys automatically whenever that spec changes.

Order of use: `ecr-repo` → `lambda-function` → `api`. `ci-role` is independent and can be added any time. `placeholder` is set up once per AWS account, before the first function.

## Examples

| Example | What it is | Docs |
|---|---|---|
| `examples/devez.example.yaml` | A complete `devez.yaml` | [docs/schema](docs/schema/README.md) |
| `examples/hello-lambda` | Minimal TypeScript Lambda used to test devEZ | [docs/examples/hello-lambda](docs/examples/hello-lambda/README.md) |

## Config file

Every app describes what it needs in `devez.yaml`. Fields, limits and validation: [docs/schema](docs/schema/README.md).

## Using a module

```hcl
module "ecr" {
  source = "git::https://github.com/The-Cool-Thing/devez-modules.git//modules/ecr-repo?ref=v0.1.0"

  app  = "mytickits"
  env  = "dev"
  name = "get-ticket"
}
```

Always pin `ref` to a tag. Never point at `main`, or a change here could silently change every app.

## Versioning

- Tags follow `vMAJOR.MINOR.PATCH`.
- **MAJOR**: breaking change (renamed input, resource replaced). Apps must update their config.
- **MINOR**: new module or new optional input.
- **PATCH**: fixes only.

Upgrade `dev` first. Move `prd` to the new tag only after `dev` works.

## Requirements

- OpenTofu >= 1.10 (needed for S3 state locking without DynamoDB)
- AWS provider ~> 6.0
