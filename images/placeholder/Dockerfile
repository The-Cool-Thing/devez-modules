# Stage 1: compile TypeScript to JavaScript.
FROM node:22-slim AS build
WORKDIR /build
COPY package.json package-lock.json ./
RUN npm ci
COPY tsconfig.json ./
COPY src ./src
RUN npm run build && npm prune --omit=dev

# Stage 2: AWS's official Lambda base image for Node.js 22. Only the compiled code goes in.
FROM public.ecr.aws/lambda/nodejs:22
COPY --from=build /build/dist/ ${LAMBDA_TASK_ROOT}/
COPY --from=build /build/node_modules/ ${LAMBDA_TASK_ROOT}/node_modules/
CMD ["index.handler"]
