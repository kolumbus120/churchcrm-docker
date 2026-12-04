#!/bin/bash
set -e

PERSISTENT_CONFIG="/var/www/html/config/Config.php"
ACTIVE_CONFIG="/var/www/html/Include/Config.php"

# Upstream's opt-in single-disk mode (ChurchCRM 7.9.0+). Its entrypoint links Include/Config.php
# and Images/{Person,Family} into /var/lib/churchcrm, so Config.php is written there and this
# script must neither copy it nor seed Images/.
PERSISTENT_DATA=0
if [ "${CHURCHCRM_PERSISTENT_DATA:-0}" = 1 ]; then
    if ! command -v churchcrm-entrypoint >/dev/null 2>&1; then
        echo "[ChurchCRM] CHURCHCRM_PERSISTENT_DATA=1 needs ChurchCRM 7.9.0 or newer." >&2
        exit 1
    fi
    PERSISTENT_DATA=1
    PERSISTENT_CONFIG="/var/lib/churchcrm/Config.php"
    if [ ! -f "$PERSISTENT_CONFIG" ] && [ -f /var/www/html/config/Config.php ]; then
        echo "[ChurchCRM] Move config/Config.php to /var/lib/churchcrm/Config.php before enabling CHURCHCRM_PERSISTENT_DATA=1." >&2
        exit 1
    fi
fi

# Config.php is generated only when MYSQL_DB_PASSWORD is set. Without it the container behaves
# like the upstream image (setup wizard at /setup).
if [ ! -f "$PERSISTENT_CONFIG" ] && [ -n "${MYSQL_DB_PASSWORD:-}" ]; then
    if [ -z "${CHURCHCRM_URL:-}" ]; then
        echo "[ChurchCRM] CHURCHCRM_URL is required when MYSQL_DB_PASSWORD is set." >&2
        exit 1
    fi
    echo "[ChurchCRM] Config.php not found, generating from environment variables..."
    mkdir -p "$(dirname "$PERSISTENT_CONFIG")"
    # var_export() quotes and escapes values, so special characters in the password are safe.
    php -r '
        $q = function (string $k, string $d = ""): string {
            $v = getenv($k);
            return var_export(($v === false || $v === "") ? $d : $v, true);
        };
        $php = "<?php\n"
            . "\$sSERVERNAME = " . $q("MYSQL_DB_HOST", "localhost") . ";\n"
            . "\$dbPort = " . $q("MYSQL_DB_PORT", "3306") . ";\n"
            . "\$sUSER = " . $q("MYSQL_DB_USER", "root") . ";\n"
            . "\$sPASSWORD = " . $q("MYSQL_DB_PASSWORD") . ";\n"
            . "\$sDATABASE = " . $q("MYSQL_DB_NAME", "churchcrm") . ";\n"
            . "\$sRootPath = " . $q("CHURCHCRM_ROOT_PATH") . ";\n"
            . "\$bLockURL = FALSE;\n"
            . "\$URL[0] = " . $q("CHURCHCRM_URL") . ";\n"
            . "error_reporting(E_ERROR);\n"
            . "require_once(dirname(__FILE__) . DIRECTORY_SEPARATOR . \x27LoadConfigs.php\x27);\n";
        if (file_put_contents($argv[1], $php) === false) {
            fwrite(STDERR, "[ChurchCRM] could not write Config.php\n");
            exit(1);
        }
    ' -- "$PERSISTENT_CONFIG"
    chmod 600 "$PERSISTENT_CONFIG"
    echo "[ChurchCRM] Config.php generated."
fi

# Seed Images/ when it is a fresh volume/bind mount (existing files are never overwritten).
if [ "$PERSISTENT_DATA" = 0 ] && [ -d /opt/churchcrm-Images.dist ]; then
    mkdir -p /var/www/html/Images 2>/dev/null || true
    (cd /opt/churchcrm-Images.dist && tar cf - .) \
        | tar xf - --skip-old-files -C /var/www/html/Images 2>/dev/null \
        || echo "[ChurchCRM] WARNING: could not populate /var/www/html/Images, check that it is writable by UID 33" >&2
fi

if [ "$PERSISTENT_DATA" = 0 ] && [ -f "$PERSISTENT_CONFIG" ]; then
    cp "$PERSISTENT_CONFIG" "$ACTIVE_CONFIG"
    chmod 600 "$ACTIVE_CONFIG"
fi

# Hand over to the upstream entrypoint where the base image has one.
if command -v churchcrm-entrypoint >/dev/null 2>&1; then
    exec churchcrm-entrypoint "$@"
fi
exec "$@"
