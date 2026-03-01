# Magento Docker Stack Notes

## Docker stack added. Key files:
- docker-compose.yml with nginx→varnish→php-fpm, backend services (MariaDB 11.4, Valkey 8, RabbitMQ 4.1, OpenSearch 3), frontend/backend networks, persistent volumes, healthchecks. Scale PHP with `docker compose up --scale php-fpm=3`.
- php/Dockerfile (multi-stage base) installing PHP 8.4 extensions, redis, opcache tuning, copies app, uses entrypoint.
- `php/php.ini` production php.ini with `opcache/session` to Valkey.
- `nginx/default.conf` plus shared `nginx/magento_server_common.conf` for Magento `locations/upstream/resolver`.
- `varnish/default.vcl` tuned for Magento FPC, admin bypass, purge ACL.
- `scripts/entrypoint.sh` installs Magento if not present, wires DB/cache/queue/OpenSearch vars, optional sample data, sets production mode, runs di compile + static deploy, ensures writable dirs.
-.dockerignore to keep build lean.
- .env.example with secrets/placeholders.
Recommended layout (already used):
  - docker-compose.yml
  - nginx/ (nginx configs)
  - varnish/ (VCL)
  - php/ (Dockerfile, php.ini)
  - scripts/ (entrypoint.sh)
  - secrets/ (if you add Docker secrets)
  - .env (copy from .env.example, not committed)
  Next steps:
1. Place Magento 2.4.8-p3 source in this root and add your `auth.json/COMPOSER_AUTH` if sample data is needed.
2. Create `.env `from .env.example with strong passwords.
3. Build and start: `docker compose build && docker compose up -d --scale php-fpm=3`.
4. Verify: Varnish on port 80, RabbitMQ UI on 15672, nginx health /healthz.

## Dynamic code updates
- Production-like (default): PHP image bakes source, vendor, generated, static assets. Changes to `app/`, `composer.json`, `composer.lock` require rebuilding the `php-fpm` image: `docker compose build php-fpm && docker compose up -d --no-deps php-fpm`.
- Dev override option: create `docker-compose.override.yml` that bind-mounts your app into the PHP containers:
  ```yaml
  services:
    php-fpm:
      volumes:
        - ./app:/var/www/html
        - media_data:/var/www/html/pub/media
  ```
  Then run `composer install` inside the container (`docker compose exec php-fpm composer install`) to sync vendor. Use this only for iterative dev; rebuild image for production parity.

## Static content (`pub/static`)
- In this stack, `setup:static-content:deploy` runs during image build/first boot. For fresh assets after code or locale changes, rerun inside a PHP container:
  ```bash
  docker compose exec php-fpm php bin/magento setup:static-content:deploy -f
  ```
  For full production parity, rebuild the PHP image so Nginx/Varnish serve the new assets from the baked image.

## Logs
- Aggregate follow: `docker compose logs -f` or per service `docker compose logs -f nginx varnish php-fpm db valkey rabbitmq opensearch`.
- Service-specific:
  - Nginx: `docker compose exec nginx tail -n 200 /var/log/nginx/access.log /var/log/nginx/error.log`
  - Varnish: `docker compose exec varnish varnishlog` (live) or `varnishncsa`.
  - PHP-FPM: `docker compose exec php-fpm tail -n 200 var/log/system.log var/log/exception.log`
  - MariaDB: `docker compose exec db tail -n 200 /var/log/mysql/error.log`
  - RabbitMQ: `docker compose exec rabbitmq rabbitmq-diagnostics status`
  - OpenSearch: `docker compose exec opensearch tail -n 200 /usr/share/opensearch/logs/opensearch.log`

## Database access
- CLI inside container:
  ```bash
  docker compose exec db mariadb -u${DB_USER:-magento} -p${DB_PASSWORD:-magento} ${DB_NAME:-magento}
  ```
- From host GUI/CLI: add a one-off override to publish 3306, e.g. in `docker-compose.override.yml`:
  ```yaml
  services:
    db:
      ports:
        - "3306:3306"
  ```
  Use host `127.0.0.1`, user/password from `.env`.
