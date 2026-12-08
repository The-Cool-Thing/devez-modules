# hello-lambda

A minimal TypeScript Lambda used to test devEZ end to end. It answers `GET /hello` with a JSON message.

[← Back to repo README](../../../README.md) · [Code](../../../examples/hello-lambda)

## Why it's here

In real use, a function's code lives in the app owner's own repo, never in devEZ. This example is a **template**: it shows the smallest code layout that works with devEZ, and gives us an image to test the modules with.

## Files

| File | Purpose |
|---|---|
| `src/index.ts` | The handler. Gets the API Gateway request, returns a response |
| `test/invoke.js` | Calls the handler locally with a fake request. No AWS needed |
| `Dockerfile` | Builds the container image Lambda runs |
| `package.json` / `tsconfig.json` | TypeScript build setup |

## What the handler returns

```json
{ "message": "hello from devEZ", "method": "GET", "path": "/hello", "requestId": "..." }
```

It also writes one JSON log line per request, so requests are easy to search in CloudWatch Logs.

## Design decisions

**Container image, not zip.** Same artifact type as future EC2/k8s modules. See the [ecr-repo docs](../../modules/ecr-repo/README.md).

**Two-stage Dockerfile.** Stage 1 compiles TypeScript on a normal Node image. Stage 2 starts from AWS's official Lambda Node.js 22 image and copies in only the compiled code. The final image has no TypeScript compiler or dev dependencies.

**Built for `arm64` (Graviton).** Cheaper per request than x86. The Lambda's architecture must match the image, so the `lambda-function` module uses `arm64` by default.

**`--provenance=false` when building.** Docker's default build adds extra metadata that turns the image into a multi-image list. Lambda rejects that format, so it's turned off.

## Run locally

```bash
npm install
npm test
```

## Build and push to ECR

```bash
REPO=913039436764.dkr.ecr.ap-south-1.amazonaws.com/sandbox/dev/hello
TAG=$(git rev-parse --short HEAD)

aws ecr get-login-password --region ap-south-1 --profile devez-sandbox \
  | docker login --username AWS --password-stdin 913039436764.dkr.ecr.ap-south-1.amazonaws.com

docker build --platform linux/arm64 --provenance=false -t $REPO:$TAG .
docker push $REPO:$TAG
```

The tag is the git commit SHA. ECR tags are immutable, so every build needs a new one. If the commit hasn't changed, you can't push again under the same tag.

Later, the app's CI does these steps instead of a person.
