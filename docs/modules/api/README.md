# api

Creates the public REST API for one app in one environment: every route, the stage (URL), throttling, WAF bot protection, and permission to call each function's `live` alias.

[← Back to repo README](../../../README.md) · [Module code](../../../modules/api)

## Why this module builds all routes

A REST API is like a printed menu. Routes are lines on it, and customers only see a menu after it's printed (deployed). Every time a route changes, it must be reprinted.

If each function added its own route, nothing would know when all of them were done, so nothing would know when to redeploy. New routes wouldn't go live.

So this module takes the **full list** of routes, writes them as **one OpenAPI document**, and redeploys whenever that document changes.

## Before you use it

Each route's Lambda must already exist. Use the [lambda-function](../lambda-function/README.md) module first and pass its outputs in.

## What it creates

| Resource | Name | Purpose |
|---|---|---|
| REST API | `{app}-{env}` | All routes, from one OpenAPI spec |
| Deployment | – | Published snapshot. Replaced when routes change |
| Stage | `{env}` | The live URL: `https://<id>.execute-api.<region>.amazonaws.com/{env}` |
| Method settings | `*/*` + per route | Throttling |
| Lambda permissions | one per route | API Gateway may call that function's `live` alias, on that route only |
| WAF web ACL | `{app}-{env}-api` | Per-IP rate limit, common attack rules, optional Bot Control |
| WAF association | – | Attaches the WAF to the stage |

## Inputs

| Name | Type | Default | Description |
|---|---|---|---|
| `app` | string | required | App name |
| `env` | string | required | `dev` or `prd`. Also the stage name in the URL |
| `routes` | map(object) | required | One per function, see below |
| `throttle` | object | `{rate=100, burst=200}` | Default for all routes |
| `waf.enabled` | bool | `true` | `false` = no WAF at all. Saves its fixed monthly cost. Throttling still applies |
| `waf.ip_rate_limit` | number | `1000` | Max requests per IP per 5 minutes |
| `waf.common_rules` | bool | `true` | AWS common attack rules |
| `waf.bot_control` | bool | `false` | AWS Bot Control (extra cost) |
| `tags` | map(string) | `{}` | Extra tags |

Each `routes` entry:

| Field | Example | From |
|---|---|---|
| `route` | `GET /tickets/{id}` | `devez.yaml` |
| `function_name` | `sandbox-dev-hello` | `lambda-function` output |
| `alias_name` | `live` | `lambda-function` output |
| `alias_invoke_arn` | `arn:aws:apigateway:...` | `lambda-function` output |
| `throttle` | `{rate=20, burst=40}` or `null` | `devez.yaml` (optional) |

## Outputs

| Name | Used by |
|---|---|
| `api_url` | You, frontend, tests. Append the path: `<api_url>/hello` |
| `rest_api_id` | Debugging |
| `stage_name` | Debugging |
| `waf_acl_arn` / `waf_acl_name` | Finding the WAF in the console, checking blocked requests. `null` when WAF is off |

## Design decisions

**REST API, not HTTP API.** Only REST APIs can have WAF attached directly. HTTP APIs are cheaper but would need CloudFront in front for WAF.

**Routes as one OpenAPI spec.** No per-path Terraform resources, so nested paths like `/tickets/{id}/items` just work. The spec's hash triggers a new deployment, so route changes always go live.

**`create_before_destroy` on the deployment.** The new deployment exists before the old one is removed, so the URL never goes down during a change.

**Stage name = env.** The URL shows which environment you're calling: `.../dev/hello` vs `.../prd/hello`.

**Always calls the `live` alias.** Deploys and rollbacks move the alias, so the API never needs to change for a code deploy.

**Permissions scoped per route.** A function can only be invoked by its own method and path, with `{params}` as wildcards.

**Duplicate routes are rejected.** If two functions declare the same method and path, `plan` fails with a clear error.

**WAF can be turned off (`waf.enabled: false`).** A WAF has a fixed monthly cost (web ACL + each rule) even with zero traffic. For sandbox/dev that's usually not worth it. Turn it on for anything public in `prd`. With WAF off, API Gateway throttling still protects your Lambda bill, but nothing blocks a single abusive IP or common attacks.

**Upgrade-safe.** `moved` blocks in the module mean apps upgrading from v0.5 or earlier with WAF on keep their existing WAF: no delete and recreate.

### Throttling vs WAF: they do different jobs

| | API Gateway throttling | WAF rate limit |
|---|---|---|
| Counts | All callers together | Each IP separately |
| When exceeded | `429 Too Many Requests` | `403 Forbidden`, IP blocked until it slows down |
| Protects | Your Lambda bill and capacity | Other users from one abusive client |

You need both. Throttling alone lets one bot use up the limit for everyone.

## Gotchas

- **Request body limit.** AWS common rules block request bodies over 8 KB by default. Fine for JSON APIs. If you later need uploads, that rule needs an exception.
- **WAF rate limit is approximate.** WAF counts in short intervals, so blocking can start a few seconds late.
- **No access logs yet.** They need a one-time account-level setting (API Gateway CloudWatch role). Planned for the bootstrap repo.
- **New route returns 403 "Missing Authentication Token" right after apply.** That's API Gateway's answer for an unknown path. A new deployment takes a few seconds to reach every node: wait ~30 seconds and retry.
- **API Gateway's own timeout is 29 seconds.** That's why the schema caps `timeout` at 29.

## Example

```hcl
module "api" {
  source = "git::https://github.com/The-Cool-Thing/devez-modules.git//modules/api?ref=v0.6.0"

  app = local.cfg.app
  env = local.cfg.env

  routes = {
    for fn, f in local.cfg.functions : fn => {
      route            = f.route
      function_name    = module.lambda[fn].function_name
      alias_name       = module.lambda[fn].alias_name
      alias_invoke_arn = module.lambda[fn].alias_invoke_arn
      throttle         = try(f.throttle, null)
    }
  }

  throttle = try(local.cfg.api.throttle, null)
  waf      = try(local.cfg.api.waf, null)
}
```

Test:

```bash
curl -i "$(tofu output -raw api_url)/hello"
```
