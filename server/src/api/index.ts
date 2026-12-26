import { openStore } from "../persistence/open-store.ts";
import { createApi } from "./http-api.ts";

const port = Number(process.env.API_PORT ?? 2568);
const store = await openStore();
const masel = process.env.MASEL_API_URL && process.env.MASEL_CLIENT_ID && process.env.MASEL_CLIENT_SECRET
  ? { apiUrl: process.env.MASEL_API_URL, clientId: process.env.MASEL_CLIENT_ID, clientSecret: process.env.MASEL_CLIENT_SECRET }
  : null;
const server = createApi(store, { trustProxy: process.env.TRUST_PROXY === "1", masel }).listen(port, () => console.log(`ARROW CHAOS API listening on port ${port}`));
for (const signal of ["SIGINT", "SIGTERM"] as const) {
  process.once(signal, () => {
    server.close(() => void store.close().then(() => process.exit(0)));
    server.closeAllConnections();
  });
}
