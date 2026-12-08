# ---------- Stage 1: "vendor" = PHP libraries. Composer exists ONLY in this stage ----------
FROM composer:2.11.2 AS vendor
WORKDIR /build
# composer files first: this layer is cached until composer.json/lock change (fast rebuilds)
COPY laravel/composer.json laravel/composer.lock ./
RUN composer install --no-dev --no-scripts --no-autoloader --prefer-dist --no-interaction --ignore-platform-reqs
COPY laravel/ .
RUN composer dump-autoload --optimize --no-dev

# ---------- Stage 2: "app" = PHP-FPM + code + vendor (what actually runs) ----------
FROM php:8.3.37-fpm-alpine AS app
RUN apk add --no-cache libzip-dev  libpq-dev\
      && docker-php-ext-install pdo_mysql pdo_pgsql zip bcmath \
      && docker-php-ext-enable opcache \
      && cp "$PHP_INI_DIR/php.ini-production" "$PHP_INI_DIR/php.ini"
COPY php/php.ini $PHP_INI_DIR/conf.d/zz-namrata.ini
WORKDIR /var/www/html
COPY --from=vendor --chown=www-data:www-data /build /var/www/html

COPY --chmod=755 php/entrypoint.sh /usr/local/bin/namrata-entrypoint
ENTRYPOINT ["namrata-entrypoint"]
CMD ["php-fpm"]