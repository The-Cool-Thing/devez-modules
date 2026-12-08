// Calls the built handler with a fake API Gateway event. No AWS needed.
const { handler } = require("../dist/index.js");

handler({ httpMethod: "GET", path: "/hello" }, { awsRequestId: "local-test" }).then((res) => {
  console.log(res);
  if (res.statusCode !== 200) process.exit(1);
});
