# namrata_docker: server deploy guideline

Server: `srv1631403`, folder `~/namrata-docker`, site https://namrata.vbtek.in

The server ALWAYS runs "Way 1": code and `vendor/` come from the image (see README.md).

- ⚠️ NEVER `compose.override.yml` on the server (it replaces the image code with a live folder)
- ⚠️ NEVER `docker compose down -v` (deletes the `pg-data` volume = the whole database)
- ⚠️ NEVER `git add` / `commit` / `push` or edit code on the server: changes come only from `git pull`

All commands run in the project folder with `sudo`.

---

## A. First-time setup (new server, once)

**1. Requirements**
- Docker with the compose plugin; `systemctl is-enabled docker` → `enabled`
- Host nginx with TLS (Cloudflare origin certificate)
- git access to the repo

**2. Get the code**
```
git clone git@github.com:digitalpandit11/namrata_docker.git namrata-docker
cd namrata-docker
git config pull.ff only
```
`pull.ff only`: if the server ever has its own commits, `git pull` stops with an error instead of merging.

**3. Docker settings**
```
cp .env.example .env
nano .env
```
Set the DB values, strong passwords, and `WEB_PORT=8095`.

**4. Laravel settings**
```
cp laravel/.env.example laravel/.env
nano laravel/.env
```
```
APP_ENV=production
APP_DEBUG=false
APP_URL=https://namrata.vbtek.in
LOG_LEVEL=error
DB_CONNECTION=pgsql
DB_HOST=db
DB_PORT=5432
DB_DATABASE / DB_USERNAME / DB_PASSWORD   same as the root .env
MAIL_*  and  NOCAPTCHA_*                  real values
```

**5. Make sure there is no override file**
```
ls compose.override.yml
```
Must say `No such file`.

**6. Build, then create `APP_KEY`**
```
sudo docker compose build
sudo docker compose run --rm --no-deps laravel-php php artisan key:generate --show
```
Paste the printed `base64:...` value into `APP_KEY=` in `laravel/.env` (nano).

**7. Check, then start**
```
sudo docker compose config --quiet && echo CONFIG_OK
sudo docker compose up -d
sudo docker compose restart laravel-web
```

**8. Database and files (once)**
```
sudo docker compose exec -u www-data laravel-php php artisan migrate --force
sudo ln -s /var/www/html/storage/app/public laravel/public/storage
sudo docker compose exec -u www-data laravel-php php artisan wp:import
```
Why `ln -s` on the host (not `artisan storage:link`): nginx reads `public/` from the host folder, so the link must exist on the host. Not needed once nginx gets its own image with `public/` built in (roadmap 3e).

**9. Host nginx (once)**

In the site config for the domain: `proxy_pass http://127.0.0.1:8095;`, then:
```
sudo nginx -t && sudo systemctl reload nginx
```

**10. Run the checks in section C.**

---

## B. Every update (after a push to `main`)

```
cd ~/namrata-docker
git status --short
git pull
git log --oneline -1
sudo docker compose up -d --build
sudo docker compose restart laravel-web
```
- `git status --short` must print nothing. If it shows anything: STOP and ask.
- `git log` must show the newest commit.
- The site is down for about 10–30 seconds.

**Only if the pull added migrations:**
```
sudo docker compose exec -u www-data laravel-php php artisan migrate --force
```

`artisan optimize` is NOT needed: the entrypoint runs it every time `laravel-php` starts.

**Only `laravel/.env` changed** (no git pull, e.g. MAIL values):
```
sudo docker compose restart laravel-php
```
The entrypoint caches the config again with the new values.

---

## C. Checks after every deploy

```
sudo docker ps --format '{{.Names}}  {{.Status}}  {{.Ports}}'
sudo docker compose logs --tail 5 laravel-php
curl -s -o /dev/null -w "local -> %{http_code}\n" http://127.0.0.1:8095
curl -s -o /dev/null -w "site -> %{http_code}\n" https://namrata.vbtek.in
curl -s -o /dev/null -w "blog -> %{http_code}\n" https://namrata.vbtek.in/blog
```
Expected:
- 3 containers (`namrata-site-db` healthy, `namrata-laravel-php`, `namrata-laravel-web`)
- `127.0.0.1:8095->80/tcp`, no `0.0.0.0` anywhere
- logs end with `fpm is running, pid 1`
- all curls → `200`
- open the site in a browser: post images visible

---

## D. Rollback (site broken after a deploy)

```
git log --oneline -5
git checkout <previous-commit> -- .
sudo docker compose up -d --build
sudo docker compose restart laravel-web
```
When the fix is pushed, go back to the latest code:
```
git checkout main -- .
git pull
sudo docker compose up -d --build
sudo docker compose restart laravel-web
```

---

## E. Database backup (optional on this testing site)

```
sudo docker compose exec -T db sh -c 'pg_dump -U "$POSTGRES_USER" -Fc "$POSTGRES_DB"' > ~/namrata-db.dump
ls -lh ~/namrata-db.dump
```

---

## Server facts

| | |
|---|---|
| Host nginx site | `/etc/nginx/sites-enabled/namrata` → `proxy_pass http://127.0.0.1:8095` |
| Docker logs | limited server-wide in `/etc/docker/daemon.json` (`json-file`, 10m × 3) |
| DB volume | `namrata-docker_pg-data` (folder name = project name prefix). Old MySQL data: `namrata-docker_db-data`, delete ~2 weeks after the Postgres switch |
| Backups from the 30 Nov deploy | `~/namrata-override.bak`, `~/namrata-env.bak`, `~/namrata-db.sql` |
