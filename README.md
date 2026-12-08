# namrata_docker

Laravel site (blog for BluBoxx / bbcpl.in) running in Docker. Testing/learning site: https://namrata.vbtek.in

- Server deploy: see [deploy_guideline.md](deploy_guideline.md)
- This file: how a developer runs the project on their own PC

## What runs

| Service | Image | Job |
|---|---|---|
| `db` | `postgres:18.7-alpine` | PostgreSQL database (named volume `pg-data`) |
| `laravel-php` | built from `php/laravel.Dockerfile` | PHP-FPM + Laravel code + `vendor/` |
| `laravel-web` | `nginx:1.27.5-alpine` | serves `public/`, forwards PHP to `laravel-php:9000` |

Files:

| File | What it is |
|---|---|
| `compose.yaml` | the same file on every machine (server and PC) |
| `compose.override.example.yml` | template for local development (Way 2) |
| `.env.example` | template for the root `.env` (Docker / PostgreSQL settings) |
| `laravel/.env.example` | template for `laravel/.env` (Laravel settings) |
| `php/laravel.Dockerfile` | multi-stage build: stage `vendor` (Composer) then stage `app` (PHP) |
| `php/entrypoint.sh` | runs at container start: storage folders, ownership, `artisan optimize` |
| `php/php.ini` | PHP settings on top of `php.ini-production` |
| `nginx/laravel.conf` | nginx config inside `laravel-web` |

Never in git: `.env`, `laravel/.env`, `compose.override.yml`, `laravel/vendor`, `laravel/storage` contents.

## Two ways to run it

| | Way 1: "just run it" | Way 2: "developing" |
|---|---|---|
| Code comes from | the image | your PC folder `./laravel` |
| `compose.override.yml` | no | yes |
| After a code change | rebuild: `docker compose up -d --build` | reload the browser |
| `vendor/` | already in the image | run Composer once (step 5) |
| Used on | the server (always), or a PC to see the site | developer PCs |

Way 2 is the same setup radical_lms uses on developer PCs.

## Requirements

- Docker Desktop running (Windows: Settings → Resources → WSL integration → Ubuntu ON)
- git and access to the GitHub repo
- No `sudo` needed on a PC with Docker Desktop

## First-time setup

**1. Get the code**
```
git clone git@github.com:digitalpandit11/namrata_docker.git
cd namrata_docker
```

**2. Docker settings (root `.env`)**
```
cp .env.example .env
nano .env
```
Set `DB_NAME`, `DB_USER`, `DB_PASSWORD` (any values locally, password not empty). Postgres reads them only on the FIRST start (empty volume), so set them before step 6. Leave `WEB_PORT` empty (default 8081).

**3. Laravel settings (`laravel/.env`)**
```
cp laravel/.env.example laravel/.env
nano laravel/.env
```
Change for local:
```
APP_ENV=local
APP_DEBUG=true
APP_URL=http://localhost:8081
DB_CONNECTION=pgsql
DB_HOST=db
DB_PORT=5432
DB_DATABASE=   same as DB_NAME in the root .env
DB_USERNAME=   same as DB_USER
DB_PASSWORD=   same as DB_PASSWORD
```
`DB_HOST=db`: inside Docker the service name is the hostname.

**4. Way 2 only: local dev override**
```
cp compose.override.example.yml compose.override.yml
```

**5. Way 2 only: install PHP libraries (`vendor/`)**

The override lays `./laravel` over the image's code, which hides the image's `vendor/`. `vendor/` is not in git, so create it once:
```
docker run --rm -v "$(pwd)/laravel:/app" -w /app composer:2.11.2 install
```

**6. Start**
```
docker compose up -d --build
docker compose restart laravel-web
docker compose ps
```
3 containers up, `db` shows `healthy`.

**7. One-time Laravel setup**
```
docker compose exec laravel-php php artisan key:generate --show
```
Copy the printed `base64:...` value into `APP_KEY=` in `laravel/.env` (the container mounts `.env` read-only, so artisan can't write it). Then:
```
docker compose restart laravel-php
docker compose exec laravel-php chown -R www-data:www-data storage bootstrap/cache
docker compose exec -u www-data laravel-php php artisan migrate
docker compose exec -u www-data laravel-php php artisan storage:link
docker compose exec -u www-data laravel-php php artisan wp:import
```
- `chown`: Way 2 skips the entrypoint, which normally fixes ownership
- `migrate`: required, sessions and cache are stored in the database
- `wp:import`: fills the blog from the bbcpl.in WordPress API

**8. Open** http://localhost:8081

## After `git pull`

| What changed | Run |
|---|---|
| only PHP / Blade code | Way 2: nothing, reload. Way 1: `docker compose up -d --build` + `docker compose restart laravel-web` |
| `laravel/composer.lock` | Way 2: step 5 again. Way 1: `up -d --build` |
| new migration files | `docker compose exec -u www-data laravel-php php artisan migrate` |
| `php/*` (Dockerfile, php.ini, entrypoint) | `docker compose up -d --build` + `docker compose restart laravel-web` |
| `compose.yaml` or `nginx/laravel.conf` | `docker compose up -d` + `docker compose restart laravel-web` |
| `compose.override.example.yml` | compare with your `compose.override.yml` and copy the changes |
| CSS / Tailwind sources | `public/build` is committed; rebuild it only if you change styles |

Why `restart laravel-web`: nginx looks up the IP of `laravel-php` only when it starts. A recreated `laravel-php` can get a new IP → 502 until nginx restarts.

Test "server mode" on your PC (ignores your override):
```
docker compose -f compose.yaml up -d --build
docker compose restart laravel-web
```
Back to Way 2: `docker compose up -d` + `docker compose restart laravel-web`.

## Useful commands

```
docker compose ps                                   status
docker compose logs -f laravel-php                  PHP logs (also laravel/storage/logs)
docker compose exec -u www-data laravel-php php artisan <command>
docker compose exec laravel-php php -m              loaded PHP extensions
docker compose down                                 stop + remove containers (database is KEPT)
```

## Rules

- ⚠️ NEVER `docker compose down -v`: it deletes the `pg-data` volume = the whole database
- Run artisan with `-u www-data`, otherwise files become root-owned → permission errors
- Never commit `.env`, `laravel/.env` or `compose.override.yml`
- Work on `main`, test locally before pushing
