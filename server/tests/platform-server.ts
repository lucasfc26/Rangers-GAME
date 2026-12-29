import { createServer, type IncomingMessage, request } from "node:http";
import { connect } from "node:net";
import { createApi } from "../src/api/http-api.ts";
import { createGameServer } from "../src/app.ts";
import { FileStore } from "../src/persistence/file-store.ts";
import { ArenaRoom } from "../src/rooms/arena-room.ts";

/**
 * The game as it runs in production: under /rangers behind a proxy, only for accounts, which come from
 * the launch token of a platform. The platform here is a stand-in that knows one token and takes every report.
 */
const LAUNCH_TOKEN = "launch-token-for-tests-only";
const port = Number(process.env.PORT);
const [gamePort, apiPort, platformPort] = [port + 1000, port + 1001, port + 1002];

process.env.REQUIRE_ACCOUNT = "1";
const store = new FileStore();
ArenaRoom.store = store;

createServer(async (incoming, response) => {
  const chunks: Buffer[] = [];
  for await (const chunk of incoming as AsyncIterable<Buffer>) chunks.push(chunk);
  const known = !incoming.url?.endsWith("/auth/validate") || JSON.parse(Buffer.concat(chunks).toString()).token === LAUNCH_TOKEN;
  response.writeHead(known ? 200 : 401, { "content-type": "application/json" });
  response.end(JSON.stringify(known ? { userId: "u1", username: "ana", displayName: "Ana" } : { error: "expired" }));
}).listen(platformPort);
createApi(store, { masel: { apiUrl: `http://localhost:${platformPort}`, clientId: "test", clientSecret: "test" } }).listen(apiPort);
await createGameServer().listen(gamePort);

/** Like the site around the game: anything outside /rangers is not ours. */
function route(incoming: IncomingMessage): { port: number; path: string } | null {
  const path = /^\/rangers(\/.*)$/.exec(incoming.url ?? "")?.[1];
  return path ? { port: path.startsWith("/api/") ? apiPort : gamePort, path } : null;
}
const proxy = createServer((incoming, response) => {
  const target = route(incoming);
  if (!target) {
    response.writeHead(404).end("some other site");
    return;
  }
  const { method, headers } = incoming;
  incoming.pipe(
    request({ ...target, method, headers }, (answer) => {
      response.writeHead(answer.statusCode ?? 502, answer.headers);
      answer.pipe(response);
    }),
  );
});
proxy.on("upgrade", (incoming, socket, head) => {
  const target = route(incoming);
  if (!target) {
    socket.destroy();
    return;
  }
  const upstream = connect(target.port, "localhost", () => {
    const headers = Object.entries(incoming.headers).map(([name, value]) => `${name}: ${value}\r\n`);
    upstream.write(`GET ${target.path} HTTP/1.1\r\n${headers.join("")}\r\n`);
    upstream.write(head);
    upstream.pipe(socket).pipe(upstream);
  });
  upstream.on("error", () => socket.destroy());
  socket.on("error", () => upstream.destroy());
});
proxy.listen(port, () => console.log(`Platform server on port ${port}`));
