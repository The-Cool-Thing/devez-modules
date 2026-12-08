import type { APIGatewayProxyEvent, APIGatewayProxyResult, Context } from "aws-lambda";

// Entry point. API Gateway (REST API, Lambda proxy integration) calls this for each request.
export const handler = async (
  event: APIGatewayProxyEvent,
  context: Context,
): Promise<APIGatewayProxyResult> => {
  // One JSON line per request, easy to search in CloudWatch Logs.
  console.log(JSON.stringify({ msg: "request", method: event.httpMethod, path: event.path, requestId: context.awsRequestId }));

  return {
    statusCode: 200,
    headers: { "content-type": "application/json" },
    body: JSON.stringify({
      message: "hello from devEZ",
      method: event.httpMethod,
      path: event.path,
      requestId: context.awsRequestId,
    }),
  };
};
