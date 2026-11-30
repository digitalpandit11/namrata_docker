#!/bin/sh
# Runs every time the laravel-php container starts, BEFORE php-fpm (like radical_lms lms-entrypoint).
set -e
cd /var/www/html

# 1. Folders Laravel needs (storage/ may be a brand-new empty folder or volume)
mkdir -p storage/framework/cache/data storage/framework/sessions storage/framework/views \
         storage/logs storage/app/public bootstrap/cache

# 2. php-fpm workers run as www-data: fix ownership, but only where it is wrong (fast)
find storage bootstrap/cache ! -user www-data -exec chown www-data:www-data {} +

# 3. Cache config, routes and views as www-data (replaces manual "artisan optimize").
#    Only when settings exist and we are starting php-fpm (not for one-off commands).
if { [ -f .env ] || [ -n "$APP_KEY" ]; } && [ "$1" = "php-fpm" ]; then
  su -s /bin/sh www-data -c "php artisan optimize" \
    || echo "namrata-entrypoint: WARNING artisan optimize failed, starting anyway" >&2
fi

# 4. Hand over to the main process (php-fpm becomes PID 1)
exec "$@"
