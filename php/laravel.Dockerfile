FROM php:8.3.37-fpm-alpine
RUN apk add --no-cache libzip-dev unzip git \
      && docker-php-ext-install pdo_mysql zip bcmath
COPY --from=composer:2.11.2 /usr/bin/composer /usr/bin/composer
WORKDIR /var/www/html