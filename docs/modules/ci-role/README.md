# ci-role

Lets one GitHub repo deploy one app/env to AWS, **without storing any AWS keys in GitHub**.

[← Back to repo README](../../../README.md) · [Module code](../../../modules/ci-role)

## Why this module exists

CI needs to push images and update Lambdas. The old way is to create AWS access keys and paste them into GitHub secrets. Those keys never expire, and if they leak, anyone can use them.

Instead, GitHub proves who it is to AWS on every run (OIDC), and AWS hands back credentials that expire in 1 hour.

## How it works

```
GitHub Actions run (repo X, branch main)
   │  "I'm repo X on main", signed by GitHub
   ▼
AWS checks: is it the allowed repo? the allowed branch?
   │  yes
   ▼
Temporary credentials for the deploy role (1 hour)
```

## What it creates

| Resource | Name | Purpose |
|---|---|---|
| OIDC provider | `token.actions.githubusercontent.com` | AWS trusts GitHub's signed identity. **One per AWS account** |
| IAM role | `{app}-{env}-ci-deploy` | What CI runs as |
| IAM policy | `deploy` | Push images, deploy Lambdas, for this app/env only |

## What the role can and can't do

| Can | Scope |
|---|---|
| Log in to ECR | Account-wide (AWS doesn't allow narrowing this one) |
| Push and read images | ECR repos `{app}/{env}/*` |
| Update code, publish version, move alias | Lambdas `{app}-{env}-*` |

It **can't** create or delete anything, change IAM, touch other apps, or touch the other env. A `dev` role can't deploy to `prd`.

## Inputs

| Name | Type | Default | Description |
|---|---|---|---|
| `app` | string | required | App name |
| `env` | string | required | `dev` or `prd` |
| `github_repository` | string | required | `owner/repo` allowed to deploy |
| `branches` | list(string) | `["main"]` | Branches allowed to deploy |
| `github_owner_id` | number | `null` | Numeric owner ID. Needed for repos created after mid-2026 (see below) |
| `github_repository_id` | number | `null` | Numeric repo ID. Set together with `github_owner_id` |
| `create_oidc_provider` | bool | `true` | Set `false` if the account already has one |
| `oidc_provider_arn` | string | `null` | Existing provider, when `create_oidc_provider = false` |
| `tags` | map(string) | `{}` | Extra tags |

## Outputs

| Name | Used by |
|---|---|
| `role_arn` | App repo's GitHub settings, as variable `AWS_DEPLOY_ROLE_ARN` |
| `role_name` | Debugging |
| `oidc_provider_arn` | Other `ci-role` modules in the same account |
| `trusted_subjects` | Debugging: the exact GitHub identities the role accepts |

## GitHub's two identity formats (important)

GitHub signs every workflow run with an identity string (the `sub` claim). The role only accepts an exact match. There are two formats:

| Format | Looks like | Used by |
|---|---|---|
| Classic | `repo:The-Cool-Thing/my-app:ref:refs/heads/main` | Repos created before mid-2026 |
| Immutable | `repo:The-Cool-Thing@189529513/my-app@1488852547:ref:refs/heads/main` | Repos created after mid-2026, renamed/transferred repos, or repos that opted in |

The immutable format adds permanent numeric IDs. If someone deletes your repo and creates a new one with the same name, it gets a different ID and **can't** use your role. That's safer.

**Which one to use:**
- Set `github_owner_id` + `github_repository_id` → role trusts **only** the immutable format.
- Leave both unset → role trusts the classic format.

Find the IDs:

```bash
gh api repos/<owner>/<repo> --jq '{owner_id: .owner.id, repo_id: .id}'
```

If unsure which format GitHub sends, set the IDs. New repos always need them.

## Design decisions

**Exact repo + branch match, not wildcards.** The trust policy uses `StringEquals` on `repo:<owner>/<repo>:ref:refs/heads/<branch>`. A fork, another repo, or a feature branch can't deploy.

**One role per app per env.** `dev` and `prd` get separate roles. Later, `prd` can require a different branch, tag, or a GitHub environment with manual approval.

**OIDC provider created here, with an opt-out.** It can exist only once per account. With one app per account (our model), creating it here is simplest. If a second app ever shares the account, set `create_oidc_provider = false` and pass the existing ARN. Later this belongs in the bootstrap repo.

**No thumbprint.** AWS validates GitHub's certificate itself, so the old thumbprint list isn't needed.

**Can't create resources.** Infra changes go through `tofu apply` by a person. CI only ships code.

## Gotchas

- **"Not authorized to perform sts:AssumeRoleWithWebIdentity"** in CI means GitHub's identity didn't match. Check, in this order:
  1. **Identity format.** New repos use the immutable format. Set `github_owner_id` and `github_repository_id`. (This was the cause on `devez-sandbox-app`.)
  2. Repo name and branch match exactly (case matters).
  3. The workflow has `permissions: id-token: write`.
  Compare `tofu output` → `trusted_subjects` with what the repo sends.
- **Second app in the same account:** `create_oidc_provider = true` again would fail with "already exists".

## Example

```hcl
module "ci" {
  source = "git::https://github.com/The-Cool-Thing/devez-modules.git//modules/ci-role?ref=v0.5.0"

  app               = local.cfg.app
  env               = local.cfg.env
  github_repository    = "The-Cool-Thing/devez-sandbox-app"
  github_owner_id      = 189529513  # gh api repos/<owner>/<repo> --jq .owner.id
  github_repository_id = 1488852547 # gh api repos/<owner>/<repo> --jq .id
}
```
