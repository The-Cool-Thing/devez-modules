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
  examples/     Example devez.yaml
  docs/         Detailed docs, same folder layout as modules/
```

## Modules

| Module | What it creates | Status | Docs |
|---|---|---|---|
| `ecr-repo` | ECR repo for one function's container images | Ready (v0.1.0) | [docs/modules/ecr-repo](docs/modules/ecr-repo/README.md) |
| `api` | REST API Gateway + WAF for one app in one env | Planned | – |
| `lambda-route` | Lambda (from image) + route on the API | Planned | – |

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
