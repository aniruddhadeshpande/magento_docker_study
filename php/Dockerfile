# syntax=docker/dockerfile:1.7

FROM composer:2 AS vendor

FROM php:8.4-fpm-bookworm AS base

# Install system dependencies
RUN apt-get update \ 
    && apt-get install -y --no-install-recommends \
       gnupg \
       zip unzip \
       git \
       libicu-dev \
       libxml2-dev \
       libzip-dev \
       libxslt1.1 libxslt1-dev \
       libpng-dev libjpeg-dev libfreetype6-dev \
       libonig-dev \
       libssh-dev \
       mariadb-client \
    && docker-php-ext-configure gd --with-freetype --with-jpeg \
    && docker-php-ext-install -j$(nproc) \
       intl \
       bcmath \
       gd \
       pdo_mysql \
       soap \
       zip \
       xsl \
       opcache \
    && pecl install redis \
    && docker-php-ext-enable redis \
    && rm -rf /var/lib/apt/lists/*

# Opcache tuning for production
COPY php.ini /usr/local/etc/php/conf.d/custom.ini

WORKDIR /var/www/html

# Copy composer from vendor stage
COPY --from=vendor /usr/bin/composer /usr/local/bin/composer

# Copy application code (assumes Magento sources in build context)
COPY . /var/www/html

# Permissions
RUN chown -R www-data:www-data /var/www/html

# Entrypoint script to handle first-run install and compile
COPY ../scripts/entrypoint.sh /usr/local/bin/entrypoint.sh
RUN chmod +x /usr/local/bin/entrypoint.sh

USER www-data

ENTRYPOINT ["/usr/local/bin/entrypoint.sh"]
CMD ["php-fpm"]
