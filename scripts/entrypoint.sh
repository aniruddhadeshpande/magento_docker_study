#!/bin/bash
set -euo pipefail

APP_DIR=/var/www/html
cd "$APP_DIR"

# Default env values
: "${DB_HOST:=db}"
: "${DB_PORT:=3306}"
: "${DB_NAME:=magento}"
: "${DB_USER:=magento}"
: "${DB_PASSWORD:=magento}"
: "${CACHE_HOST:=valkey}"
: "${CACHE_PORT:=6379}"
: "${CACHE_PASSWORD:=}"
: "${QUEUE_HOST:=rabbitmq}"
: "${QUEUE_PORT:=5672}"
: "${QUEUE_USER:=magento}"
: "${QUEUE_PASSWORD:=magento}"
: "${QUEUE_VHOST:=/}"
: "${OPENSEARCH_HOST:=opensearch}"
: "${OPENSEARCH_PORT:=9200}"
: "${OPENSEARCH_PREFIX:=magento}"
: "${BASE_URL:=http://localhost/}"
: "${ADMIN_URI:=admin}"  # path only, no slash
: "${ADMIN_USER:=admin}"
: "${ADMIN_PASSWORD:=Admin123!}"
: "${ADMIN_EMAIL:=admin@example.com}"
: "${ADMIN_FIRSTNAME:=Admin}"
: "${ADMIN_LASTNAME:=User}"
: "${LANGUAGE:=en_US}"
: "${CURRENCY:=USD}"
: "${TIMEZONE:=UTC}"
: "${SAMPLE_DATA:=true}"

wait_for_db() {
  echo "Waiting for MariaDB at ${DB_HOST}:${DB_PORT}..."
  until mysql -h"${DB_HOST}" -P"${DB_PORT}" -u"${DB_USER}" -p"${DB_PASSWORD}" -e "SELECT 1" "${DB_NAME}" >/dev/null 2>&1; do
    sleep 5
  done
  echo "MariaDB is up."
}

if [ ! -f "$APP_DIR/app/etc/env.php" ]; then
  wait_for_db

  php bin/magento setup:install \
    --base-url="$BASE_URL" \
    --db-host="$DB_HOST" --db-name="$DB_NAME" --db-user="$DB_USER" --db-password="$DB_PASSWORD" --db-port="$DB_PORT" \
    --backend-frontname="$ADMIN_URI" \
    --admin-firstname="$ADMIN_FIRSTNAME" --admin-lastname="$ADMIN_LASTNAME" \
    --admin-email="$ADMIN_EMAIL" --admin-user="$ADMIN_USER" --admin-password="$ADMIN_PASSWORD" \
    --language="$LANGUAGE" --currency="$CURRENCY" --timezone="$TIMEZONE" \
    --use-rewrites=1 --use-secure=1 --use-secure-admin=1 \
    --session-save=redis \
    --session-save-redis-host="$CACHE_HOST" \
    --session-save-redis-port="$CACHE_PORT" \
    --session-save-redis-password="$CACHE_PASSWORD" \
    --cache-backend=redis \
    --cache-backend-redis-server="$CACHE_HOST" \
    --cache-backend-redis-port="$CACHE_PORT" \
    --cache-backend-redis-password="$CACHE_PASSWORD" \
    --page-cache=redis \
    --page-cache-redis-server="$CACHE_HOST" \
    --page-cache-redis-port="$CACHE_PORT" \
    --page-cache-redis-password="$CACHE_PASSWORD" \
    --amqp-host="$QUEUE_HOST" --amqp-port="$QUEUE_PORT" --amqp-user="$QUEUE_USER" --amqp-password="$QUEUE_PASSWORD" --amqp-virtualhost="$QUEUE_VHOST" \
    --search-engine=opensearch \
    --opensearch-host="$OPENSEARCH_HOST" --opensearch-port="$OPENSEARCH_PORT" \
    --opensearch-index-prefix="$OPENSEARCH_PREFIX" \
    --opensearch-enable-auth=0 \
    --opensearch-timeout=15

  if [ "$SAMPLE_DATA" = "true" ]; then
    echo "Deploying sample data..."
    php bin/magento sampledata:deploy || true
    php bin/magento setup:upgrade
  fi

  php bin/magento deploy:mode:set production
  php bin/magento setup:di:compile
  php bin/magento setup:static-content:deploy -f
fi

# Ensure writable dirs
mkdir -p var generated pub/static pub/media
chown -R www-data:www-data var generated pub/static pub/media
chmod -R ug+rw var generated pub/static pub/media

exec "$@"
