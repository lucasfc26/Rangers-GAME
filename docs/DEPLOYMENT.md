# Playing online

Everyone plays on one official server. Its rooms appear in the game's list; players cannot host their own.

`npm run server` is only for development: the game started with `npm run play` connects to it.

## Beside the MaselCorp store (production)

The game runs under `/rangers` of the store's site, and only people who open it from the platform can play.

1. In `infrastructure/.env` set `POSTGRES_PASSWORD`, `MASEL_API_URL`, `MASEL_CLIENT_ID` and `MASEL_CLIENT_SECRET`. `DOMAIN` must be set too, although its Nginx does not run here.
2. Start or update, in `infrastructure`:

   ```bash
   sudo docker compose -f compose.yaml -f compose.masel.yaml up -d --build --wait
   ```

3. The host's Nginx removes `/rangers` and forwards `/rangers/api/` to `127.0.0.1:8093` and everything else, WebSockets included, to `127.0.0.1:8092`.
4. Check: `https://games.maselcorp.com.br/rangers/rooms` answers with `"version"` equal to the one in `shared/protocols/protocol.json`.

Achievements and titles show on the player's store profile. The API sends their names to the store when it starts; there is nothing to register by hand. After each match, login or change of title the server sends what the player has unlocked so far, so a report lost while the store was down is made up by the next one.

Update the server first, then publish the new Windows build.

## On its own Ubuntu 24.04 VPS

Needs a domain or subdomain whose DNS A record points at the VPS, and ports 80 and 443 open.

1. Install Docker Engine with the Compose plugin ([official steps](https://docs.docker.com/engine/install/ubuntu/)) and Certbot (`sudo apt install certbot`).
2. Copy this repository to the VPS.
3. Get the first certificate while port 80 is still free:

   ```bash
   sudo certbot certonly --standalone -d play.example.com
   ```

4. Configure:

   ```bash
   cd infrastructure
   cp .env.example .env
   chmod 600 .env
   openssl rand -hex 24   # paste as POSTGRES_PASSWORD, and set DOMAIN
   ```

5. Start:

   ```bash
   sudo docker compose up -d --build --wait
   curl https://play.example.com/api/health
   ```

6. From now on let Nginx answer renewals, so nothing has to stop (use the full path of the repository):

   ```bash
   sudo certbot reconfigure --cert-name play.example.com --webroot -w /path/to/infrastructure/nginx/acme \
     --deploy-hook "docker compose -f /path/to/infrastructure/compose.yaml exec nginx nginx -s reload"
   sudo certbot renew --dry-run
   ```

Only Nginx is reachable from outside. The database and both Node services stay on Docker's internal network.

### Operating it

Run these in `infrastructure`.

| Task | Command |
|---|---|
| Logs | `sudo docker compose logs -f game api` |
| Update after pulling new code | `sudo docker compose up -d --build --wait` |
| Backup | `sudo docker compose exec -T database pg_dump -U arrow_chaos arrow_chaos > backup.sql` |
| Restore into an empty database | `sudo docker compose exec -T database psql -U arrow_chaos arrow_chaos < backup.sql` |
| Stop, keeping data | `sudo docker compose down` |

Restarting the game service ends running matches. When the protocol version changes, everyone needs the new client. `docker compose down -v` deletes all accounts and history.

Check it from any computer: `node tools/load-test.ts --server=wss://play.example.com --rooms=1 --seconds=10`.

## Windows build

```bash
npm run build:windows
npm run build:windows -- --server=wss://play.example.com
```

Zip and share the whole `build/windows` folder: the game, its network library and `server.txt`, which holds the address so nobody has to type it. Without `--server`, the build writes `wss://games.maselcorp.com.br/rangers`. Windows will warn that the publisher is unknown, because the game is not code-signed.

The build needs `.tools/export_templates/windows_release_x86_64.exe`, from `Godot_v4.8-stable_export_templates.tpz` on the [Godot releases page](https://github.com/godotengine/godot/releases/tag/4.8-stable) (a zip file; the template is in its `templates` folder).
