// Calls the built handler with a fake API Gateway event. No AWS needed.
process.env.AWS_LAMBDA_FUNCTION_NAME = "sandbox-dev-tickets";
const { handler } = require("../dist/index.js");

handler({ httpMethod: "GET", path: "/tickets" }).then((res) => {
  console.log(res);
  if (res.statusCode !== 503) process.exit(1);
});
