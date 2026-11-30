FROM php:8.3.37-fpm-alpine
RUN apk add --no-cache libzip-dev unzip git \
      && docker-php-ext-install pdo_mysql zip bcmath \
      && cp "$PHP_INI_DIR/php.ini-production" "$PHP_INI_DIR/php.ini"
COPY php/php.ini $PHP_INI_DIR/conf.d/zz-namrata.ini
COPY --from=composer:2.11.2 /usr/bin/composer /usr/bin/composer
WORKDIR /var/www/html