# Playing online

## Option A: host from your own computer

1. `npm run server`. It listens on 2567 (game) and 2568 (statistics) and saves to `server/data/local-store.json`.
2. Friends on the same network open Settings and type `your-ip:2567` as the server address.
3. For friends elsewhere, forward TCP ports 2567 and 2568 on your router. This traffic is not encrypted; prefer option B.

## Option B: Ubuntu 24.04 VPS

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

## Windows build for friends

```bash
npm run build:windows
npm run build:windows -- --server=wss://play.example.com
```

Zip and share the whole `build/windows` folder: the game, its network library and `server.txt`, which holds the address so nobody has to type it. Without `--server`, the build writes `wss://games.maselcorp.com.br/rangers`. Windows will warn that the publisher is unknown, because the game is not code-signed.

The build needs `.tools/export_templates/windows_release_x86_64.exe`, from `Godot_v4.8-stable_export_templates.tpz` on the [Godot releases page](https://github.com/godotengine/godot/releases/tag/4.8-stable) (a zip file; the template is in its `templates` folder).
