#!/usr/bin/env bash
# Restores an encrypted backup made by backup_db.sh into an EMPTY database that already has the
# migrations applied (`supabase db push` on a new project — do NOT load seed.sql).
#
#   TARGET_DB_URL=postgresql://... BACKUP_PASSPHRASE=... scripts/restore_backup.sh pickleball-db-XXXX.tgz.enc
#
# Order: auth.users first (other tables reference it), then app data. app_config is cleared first so the
# backed-up settings replace the migration defaults.
set -euo pipefail

: "${TARGET_DB_URL:?TARGET_DB_URL is required}"
: "${BACKUP_PASSPHRASE:?BACKUP_PASSPHRASE is required}"
file="${1:?usage: restore_backup.sh <backup.tgz.enc>}"
PG_RESTORE="${PG_RESTORE:-pg_restore}"
PSQL="${PSQL:-psql}"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

openssl enc -d -aes-256-cbc -pbkdf2 -iter 200000 -pass env:BACKUP_PASSPHRASE -in "$file" -out "$work/bundle.tgz"
tar -C "$work" -xzf "$work/bundle.tgz"

"$PSQL" "$TARGET_DB_URL" -v ON_ERROR_STOP=1 -q -c "delete from public.app_config;"
# Convert to SQL and drop settings newer servers emit but older ones reject (e.g. pg_dump 17's
# transaction_timeout on a Postgres 15 target); stop on the first real error.
restore() {
  "$PG_RESTORE" --data-only --no-owner -f - "$1" | grep -v '^SET transaction_timeout' \
    | "$PSQL" "$TARGET_DB_URL" -v ON_ERROR_STOP=1 -q -o /dev/null
}
restore "$work/auth_users.dump"
restore "$work/app_data.dump"
echo "Restore complete."
