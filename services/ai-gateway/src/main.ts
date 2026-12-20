import { readConfig } from "./config.ts";
import { create } from "./server.ts";
const c = readConfig();
await create(c).listen({ host: c.HOST, port: c.PORT });
console.log("Dayleaf gateway listening on port", c.PORT);
