# devez.yaml

The one file an app owner edits. It describes what the app needs in one environment. devEZ turns it into AWS resources.

[← Back to repo README](../../README.md) · [Schema](../../schema/v1/) · [Example](../../examples/devez.example.yaml)

## Where it lives

One file per environment in the app's infra repo:

```
<app>-infra/
  envs/dev/devez.yaml
  envs/prd/devez.yaml
```

## Fields

### Top level

| Field | Required | Description |
|---|---|---|
| `version` | yes | Schema version. Currently `1` |
| `app` | yes | App name. 2–20 chars, lowercase, digits, dashes |
| `env` | yes | `dev` or `prd` |
| `aws.account_id` | yes | 12-digit account ID, **in quotes** |
| `aws.region` | yes | e.g. `ap-south-1` |
| `api` | no | API Gateway and WAF settings |
| `functions` | yes | At least one function |

### `api`

| Field | Default | Description |
|---|---|---|
| `domain` | none | Custom domain, e.g. `api.mytickits.com` |
| `throttle.rate` / `throttle.burst` | – | Default limit for all routes (requests/sec) |
| `waf.enabled` | `true` | `false` = no WAF. Saves its fixed monthly cost. Use for sandbox/dev |
| `waf.ip_rate_limit` | `1000` | Max requests per IP per 5 minutes. Min 10 |
| `waf.common_rules` | `true` | AWS managed rules for common attacks |
| `waf.bot_control` | `false` | AWS Bot Control. Costs extra |

### `functions.<name>`

| Field | Required | Default | Description |
|---|---|---|---|
| `image` | yes | – | ECR repo name for this function |
| `route` | yes | – | e.g. `GET /tickets/{id}` |
| `auth` | no | `none` | `none` or `cognito` |
| `memory` | no | `256` | MB, 128–10240 |
| `timeout` | no | `10` | Seconds, 1–29 |
| `throttle` | no | API default | Overrides `api.throttle` for this route |
| `reserved_concurrency` | no | none | Guaranteed concurrency. Use for `prd` |
| `secrets` | no | `[]` | Names read from `/{app}/{env}/{function}/{name}` |
| `env_vars` | no | `{}` | Plain, non-secret variables |

## Why these limits

- **`app` max 20, function name max 30.** Lambda names are `{app}-{env}-{function}`, and AWS caps them at 64 chars.
- **`timeout` max 29.** API Gateway cuts requests off at 29 seconds by default. A longer Lambda timeout would just run after the caller has gone.
- **Unknown fields are rejected.** A typo like `memroy` fails validation instead of being silently ignored.
- **`account_id` must be quoted.** Unquoted, YAML may read it as a number and drop leading zeros.

## Secrets

Secret **values** never go in this file or in Terraform. Only the names go here. Set the values yourself:

```bash
aws ssm put-parameter --type SecureString \
  --name /mytickits/prd/get-ticket/db_url --value "..."
```

## Validate before applying

```bash
check-jsonschema --schemafile schema/v1/devez.schema.json envs/dev/devez.yaml
```

## Schema files

The schema is split into small files that reference each other with `$ref`:

| File | Covers |
|---|---|
| `devez.schema.json` | Top level: `version`, `app`, `env`, `aws`, and links to the files below |
| `api.schema.json` | `api` block (throttle, WAF) |
| `function.schema.json` | One entry under `functions` |
| `common.schema.json` | Shared pieces, e.g. `throttle` |

A new module (RDS, EC2) gets its own file here, plus one `$ref` line in `devez.schema.json`. Always validate against `devez.schema.json`; it pulls in the rest.

## Schema versions

Each version has its own folder: `schema/v1/`, later `schema/v2/`. The `version:` field in `devez.yaml` picks which one is used.

- Adding an optional field is not a new version. Update `v1`.
- Removing or renaming a field, or changing what a field means, is a new version. Add `v2` and keep `v1` working, so existing configs don't break.
