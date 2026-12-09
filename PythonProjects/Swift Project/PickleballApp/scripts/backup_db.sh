#!/usr/bin/env bash
# Encrypted, data-only backup of the Pickleball Now database.
#
#   SUPABASE_DB_URL=postgresql://... BACKUP_PASSPHRASE=... scripts/backup_db.sh [out_dir]
#
# - Dumps DATA only (schemas public + private, plus auth.users so foreign keys restore). The schema itself
#   lives in supabase/migrations, which a restore re-applies first (see restore_backup.sh).
# - Encrypts with AES-256 (openssl, PBKDF2) so the file is safe to store as a GitHub Actions artifact in a
#   public repository. Without BACKUP_PASSPHRASE the file is unreadable — keep the passphrase somewhere safe.
# - Not covered: Storage objects (photos). Their database rows are backed up; the image files are not.
set -euo pipefail

: "${SUPABASE_DB_URL:?SUPABASE_DB_URL is required}"
: "${BACKUP_PASSPHRASE:?BACKUP_PASSPHRASE is required}"
PG_DUMP="${PG_DUMP:-pg_dump}"
out_dir="${1:-backup}"
stamp="$(date -u +%Y%m%dT%H%MZ)"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
mkdir -p "$out_dir"

"$PG_DUMP" "$SUPABASE_DB_URL" --format=custom --data-only --no-owner \
  --schema=public --schema=private --file "$work/app_data.dump"
"$PG_DUMP" "$SUPABASE_DB_URL" --format=custom --data-only --no-owner \
  --table=auth.users --file "$work/auth_users.dump"
"$PG_DUMP" --version > "$work/pg_dump_version.txt"

tar -C "$work" -czf "$work/bundle.tgz" app_data.dump auth_users.dump pg_dump_version.txt
openssl enc -aes-256-cbc -pbkdf2 -iter 200000 -salt -pass env:BACKUP_PASSPHRASE \
  -in "$work/bundle.tgz" -out "$out_dir/pickleball-db-$stamp.tgz.enc"
echo "Wrote $out_dir/pickleball-db-$stamp.tgz.enc ($(wc -c < "$out_dir/pickleball-db-$stamp.tgz.enc") bytes)"
