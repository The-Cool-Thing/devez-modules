import type { APIGatewayProxyEvent, APIGatewayProxyResult } from "aws-lambda";

// Every new devEZ function starts on this image. It answers until CI deploys the real code.
// 503 = "not ready yet", so nobody mistakes it for the real thing.
export const handler = async (event: APIGatewayProxyEvent): Promise<APIGatewayProxyResult> => {
  const fn = process.env.AWS_LAMBDA_FUNCTION_NAME ?? "unknown";
  console.log(JSON.stringify({ msg: "placeholder", function: fn, method: event.httpMethod, path: event.path }));

  return {
    statusCode: 503,
    headers: { "content-type": "application/json", "retry-after": "60" },
    body: JSON.stringify({
      status: "waiting_for_first_deploy",
      message: "This endpoint is set up by devEZ. Push your code to deploy it.",
      function: fn,
    }),
  };
};
