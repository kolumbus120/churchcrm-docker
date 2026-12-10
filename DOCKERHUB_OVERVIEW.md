# ChurchCRM Docker Hub Repository Overview

---

[![Docker Pulls](https://img.shields.io/docker/pulls/kolumbus120/churchcrm.svg)](https://hub.docker.com/r/kolumbus120/churchcrm) [![Docker Stars](https://img.shields.io/docker/stars/kolumbus120/churchcrm.svg)](https://hub.docker.com/r/kolumbus120/churchcrm) [![Image Size](https://img.shields.io/docker/image-size/kolumbus120/churchcrm/latest.svg)](https://hub.docker.com/r/kolumbus120/churchcrm) [![Latest Version](https://img.shields.io/docker/v/kolumbus120/churchcrm/latest.svg)](https://hub.docker.com/r/kolumbus120/churchcrm) [![PHP Version](https://img.shields.io/badge/php-8.4-blue.svg)](https://www.php.net) [![License](https://img.shields.io/badge/license-MIT-green.svg)](https://opensource.org/licenses/MIT)

---

> **⚠️ Port change since 7.7.1:** the container listens on **8080** (not 80). Change your mapping from `host:80` to `host:8080`. See *Upgrading* below.

## ChurchCRM Docker image with environment-based configuration

**Community image for [ChurchCRM](https://github.com/ChurchCRM/CRM), the free, open-source church management system.** Not affiliated with the ChurchCRM project.

### Relationship to the official image

Since ChurchCRM 7.8.0 the project publishes its own image, [`churchcrm/crm`](https://hub.docker.com/r/churchcrm/crm). **Since 7.8.1 every tag published here (`latest`, `7`, `7.x.y`, `7.x.y-official`) is that official image plus a thin layer** ([source](https://github.com/kolumbus120/churchcrm-docker/blob/main/Dockerfile.upstream)). The ChurchCRM code, PHP build and Apache setup are unchanged and come from upstream. The layer adds only:

| Added on top of `churchcrm/crm` | Why |
|---|---|
| `Config.php` generated from environment variables (`MYSQL_DB_*`, `CHURCHCRM_URL`) | no setup wizard and no bind-mounted config file; without `MYSQL_DB_PASSWORD` it behaves like upstream and shows the wizard |
| `upload_max_filesize` 100M, `post_max_size` 2G (as upstream), `memory_limit` 512M, `max_execution_time` 300, timezone Europe/Bratislava | upstream ships 2M upload, 256M memory, UTC |
| Whole `Images/` can be a volume (defaults are copied in on start) | upstream asks you to mount only `Images/Person` and `Images/Family` |
| `X-Forwarded-Proto` → HTTPS and `mod_remoteip` (real client IP from `X-Forwarded-For`, trusted proxies via `CRM_TRUSTED_PROXY`) | running behind a reverse proxy |
| Healthcheck inside the image | upstream defines it only in its compose file |

If you do not need any of that, use `churchcrm/crm` directly.

---

## Features

- ChurchCRM code, **PHP** (8.4 in ChurchCRM 7.8.8), PHP extensions and Apache come from the official image
- **Auto-configuration**: no installer wizard needed, `Config.php` is generated from environment variables on first start
- **Automatic updates**, checked every Tuesday and Friday at 11:00 UTC (see below)
- **Multi-architecture** support (amd64, arm64)
- **PHP limits** raised: memory_limit=512M, upload_max_filesize=100M
- **Persistent volumes** for configuration and images

---

## Quick Start

### Using Docker Run
```bash
docker run -d \
  --name churchcrm \
  -p 8080:8080 \
  -v churchcrm_config:/var/www/html/config \
  -v churchcrm_images:/var/www/html/Images \
  -v churchcrm_backup:/var/www/html/backup \
  -e MYSQL_DB_HOST=my-mariadb \
  -e MYSQL_DB_NAME=churchcrm \
  -e MYSQL_DB_USER=churchcrm \
  -e MYSQL_DB_PASSWORD=your_password \
  -e CHURCHCRM_URL=http://localhost:8080/ \
  kolumbus120/churchcrm:latest
```

### Using Docker Compose
```yaml
services:
  churchcrm:
    image: kolumbus120/churchcrm:latest
    container_name: churchcrm-app
    restart: unless-stopped
    ports:
      - '8080:8080'
    environment:
      - MYSQL_DB_HOST=churchcrm-db
      - MYSQL_DB_NAME=churchcrm
      - MYSQL_DB_USER=churchcrm
      - MYSQL_DB_PASSWORD=${MYSQL_PASSWORD}
      # public address of your instance, must end with /
      - CHURCHCRM_URL=http://localhost:8080/
    volumes:
      - churchcrm_config:/var/www/html/config
      - churchcrm_images:/var/www/html/Images
      - churchcrm_backup:/var/www/html/backup
    depends_on:
      churchcrm-db:
        condition: service_healthy

  churchcrm-db:
    image: mariadb:11.4
    container_name: churchcrm-db
    restart: unless-stopped
    environment:
      - MYSQL_DATABASE=churchcrm
      - MYSQL_USER=churchcrm
      - MYSQL_PASSWORD=${MYSQL_PASSWORD}
      - MYSQL_ROOT_PASSWORD=${MYSQL_ROOT_PASSWORD}
    healthcheck:
      test: ["CMD", "healthcheck.sh", "--connect", "--innodb_initialized"]
      interval: 10s
      timeout: 5s
      retries: 5
    volumes:
      - churchcrm_db:/var/lib/mysql

volumes:
  churchcrm_config:
  churchcrm_images:
  churchcrm_backup:
  churchcrm_db:
```

Access ChurchCRM at: **http://localhost:8080**

---

## Available Tags

| Tag | Description | Architecture |
|-----|-------------|--------------|
| `latest` | Latest stable version (auto-updates) | amd64, arm64 |
| `7` | Latest 7.x version | amd64, arm64 |
| `7.8.8` | Specific ChurchCRM version | amd64, arm64 |
| `7.8.8-official` | Same image as `7.8.8`: the official `churchcrm/crm:7.8.8-php8-apache` + thin layer (see above). Published together with every plain version tag | amd64, arm64 |

Since 7.8.1 the plain tags (`latest`, `7`, `7.x.y`) are built on the official image as well. Earlier versions were built from the release zip.

### Old tags will be removed

**Tags older than 7.6.0 (`7.3.1` to `7.5.1`) will be deleted from Docker Hub on 1 January 2027.** Releases move quickly and almost everyone should be on a recent version; running the latest one gives you the security fixes. Tags from `7.6.0` onwards stay for now.

- If you pin one of the old tags, change it to a current one (`7.8.8`, or `latest` / `7`) before that date. After removal `docker pull` of the old tag fails.
- You can jump over several versions: the database schema is upgraded automatically. Since 7.8.6 the upgrade runs when the site is opened in a browser: keep the progress page open until it finishes. Tested going directly from 7.3.3 to 7.8.1 (all intermediate steps ran in one start; data and the default admin login were kept), but only on a small database without photos or finance data. **Back up the database and the `config`, `Images` and `backup` volumes first**, and read the ChurchCRM release notes if you skip many versions.
- If you keep an old `config` volume, check `Config.php` in it: images up to about 7.3 wrote an empty `$URL[0] = '';`, which makes the new version fail with "Invalid URL". Set it to your public address, e.g. `$URL[0] = 'https://crm.example.com/';`.
- Pre-release tags such as `7.7.1-rc2` and `7.7.1-rc3` are test builds and will be removed earlier, without notice.

---

## Automatic Updates

Every Tuesday and Friday at 11:00 UTC the pipeline checks two things and rebuilds if either changed:

1. New ChurchCRM release - a new version on GitHub that is not yet on Docker Hub
2. A rebuilt official image - a new digest of `churchcrm/crm:<version>-php8-apache`, which is how PHP and OS patches reach this image

If neither changed, nothing is pushed and the digest of `latest` stays the same, so watchtower-style updaters will not restart your container for nothing. The base image digest each build was made from is recorded in the `org.opencontainers.image.base.digest` label.

---

## Comparison with the Official ChurchCRM Docker Image

Since ChurchCRM 7.8.0 there is an official image, [`churchcrm/crm`](https://hub.docker.com/r/churchcrm/crm) (`<version>-php8-apache`). It is also non-root, listens on 8080 and has the release code baked in.

| Feature | `churchcrm/crm` (official) | `kolumbus120/churchcrm` (this repo) |
|---------|---------------|------------------|
| Base | PHP, Apache, multi-stage, digest-pinned | The official image, pinned by digest, plus a thin layer |
| User / port | `www-data`, 8080 | `www-data`, 8080 |
| `Config.php` | Setup wizard, then bind-mount the file to keep it | **Generated from environment variables** (wizard still available when no password is set) |
| `upload_max_filesize` | 2M | **100M** (memory 512M, timezone Europe/Bratislava) |
| `Images/` as a volume | Mount only `Images/Person` and `Images/Family` | **Whole `Images/` can be a volume**, defaults are seeded on start |
| Reverse proxy | None | `X-Forwarded-Proto` and `mod_remoteip` |
| Healthcheck | Defined in compose only | Built into the image |
| Releases | Each ChurchCRM release | Follows upstream, checked twice a week |

If you do not need the extras above, the official image is a fine choice. Back up the database before switching between images; the database schema is upgraded automatically (open the site and wait for the upgrade to finish).

---

## Configuration

### Environment Variables

| Variable | Default | Required | Description |
|----------|---------|----------|-------------|
| MYSQL_DB_HOST | churchcrm-db | Yes | Database host |
| MYSQL_DB_NAME | churchcrm | Yes | Database name |
| MYSQL_DB_USER | churchcrm | Yes | Database user |
| MYSQL_DB_PASSWORD | - | Yes (without it the setup wizard is shown) | Database password |
| MYSQL_DB_PORT | 3306 | No | Database port |
| MYSQL_ROOT_PASSWORD | - | Yes | MySQL root password |
| CHURCHCRM_URL | - | Yes (first start) | Full URL of your instance, must end with `/` (e.g. `https://crm.example.com/`) |
| CHURCHCRM_ROOT_PATH | - | No | Subdirectory install path, e.g. `/churchcrm` |
| CRM_TRUSTED_PROXY | 172.16.0.0/12 | No | Reverse proxy IP/CIDR trusted for `X-Forwarded-For` (real client IP in logs) |
| CRM_SERVER_NAME | localhost | No | Apache `ServerName` |

### Volumes

| Volume Mount | Description | Recommended |
|--------------|-------------|-------------|
| /var/www/html/config | ChurchCRM configuration | **Yes** |
| /var/www/html/Images | Uploaded member photos and images (**capital I**, a lowercase `images` mount does not persist them). Seeded with the default assets on first start | **Yes** |
| /var/www/html/backup | ChurchCRM backups | Yes |
| /var/lib/mysql | MariaDB database data | **Yes** |

Docker creates named volumes automatically on first start. Use bind mounts if you prefer a specific host path:
```yaml
volumes:
  - /your/path/config:/var/www/html/config
  - /your/path/images:/var/www/html/Images
  - /your/path/backup:/var/www/html/backup
  - /your/path/db:/var/lib/mysql
```

---

## Upgrading to 7.7.1 and newer (port change)

**Important: the container now listens on 8080 instead of 80** and runs as non-root (`www-data`). If your compose file or `docker run` maps `host:80`, change it to `host:8080`, e.g. `-p 8080:8080` or `'8080:8080'`. The host port stays whatever you want; your reverse proxy keeps pointing at the same host port.

- Pin a version tag (e.g. `7.7.1`) in production, avoid unattended auto-updates, back up the database and `config`/`Images`/`backup` first.
- Roll back with `:7.7.0` (it listens on port 80, so switch the port back as well).
- Bind-mounted `config`, `Images` and `backup` directories must be writable by UID/GID 33 (`chown -R 33:33 ...`).
- Mount photos at `/var/www/html/Images` (**capital I**).
- Works with `security_opt: [no-new-privileges:true]` and `cap_drop: [ALL]`; no sysctl needed.
- Pre-release tags (e.g. `7.7.1-rc3`) are published only on request, never as `latest`, `7` or the plain version.

---

## Security

- Runs as non-root (`www-data`) on the unprivileged port 8080, no capabilities or sysctl needed
- No compiler or `-dev` packages in the final filesystem
- `Config.php` is generated with proper escaping (passwords with quotes, backslashes or `$` are safe)
- Fails fast with a clear message if `MYSQL_DB_PASSWORD` is set but `CHURCHCRM_URL` is empty on first start
- Real client IP in ChurchCRM audit logs behind a reverse proxy (`mod_remoteip`, trusted only from `CRM_TRUSTED_PROXY`, default `172.16.0.0/12`)
- `X-Forwarded-Proto: https` is mapped to `HTTPS=on` only when the request comes from `CRM_TRUSTED_PROXY` and also carries `X-Forwarded-For`. If your proxy is outside the default `172.16.0.0/12` (for example on another host), set `CRM_TRUSTED_PROXY` to its address
- Built on the official `churchcrm/crm` image, pinned by digest

Credit: escaping, fail-fast checks and trusted-proxy handling were inspired by [Dvalin21/churchcrm-docker](https://github.com/Dvalin21/churchcrm-docker) ([Docker Hub](https://hub.docker.com/r/dvalin21/churchcrm)).

**For production, always:**
- Use HTTPS with a reverse proxy
- Set strong MySQL passwords
- Keep image updated
- Backup your database and volumes

---

## Getting Started

1. Start the containers: `docker-compose up -d`
2. Open your browser to http://your-server:8080
3. Log in with the default credentials:
   - **Username:** `admin`
   - **Password:** `changeme`
4. Change the password immediately after first login

On first start, the entrypoint script automatically generates `Config.php` from your environment variables and saves it to the persistent `config` volume. On every subsequent start (including after image updates), the config is reloaded from the volume — no reconfiguration needed.

---

## License

This project is open source and available under the [MIT License](https://opensource.org/licenses/MIT).

---

## Support

For support, please open an issue on [GitHub](https://github.com/kolumbus120/churchcrm-docker/issues).

---

**Maintained by:** [kolumbus120](https://github.com/kolumbus120)
