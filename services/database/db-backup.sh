#!/usr/bin/env bash
set -euo pipefail

umask 077

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CRED_DIR="$CREDENTIALS_DIRECTORY"
DB_HOST="$(<"$CRED_DIR/db-host")"
DB_PORT="$(<"$CRED_DIR/db-port")"
DB_NAME="$(<"$CRED_DIR/db-name")"
DB_USER="$(<"$CRED_DIR/db-user")"
ENCRYPTION_PUB_KEY="$(<"$CRED_DIR/encryption-pub-key")"

BACKUP_DIR="$HOME/Backups/Database"
mkdir -p "$BACKUP_DIR"
chmod 700 "$BACKUP_DIR"

FILENAME="$(date +'%Y-%m-%dT%H-%M-%S').dump.age"
STAGING_DIR="$(mktemp -d "$BACKUP_DIR/.db-backup.XXXXXX")"
PGPASS_FILE="$(mktemp)"
trap 'rm -rf -- "$STAGING_DIR" "$PGPASS_FILE"' EXIT
TMP_FILE="$STAGING_DIR/$FILENAME"

cat "$CRED_DIR/db-pgpass" >"$PGPASS_FILE"

PGPASSFILE="$PGPASS_FILE" \
    PGSSLMODE=verify-full \
    PGSSLROOTCERT="$SCRIPT_DIR/rds-us-east-1-bundle.pem" \
    pg_dump -h "$DB_HOST" -p "$DB_PORT" -U "$DB_USER" \
    -d "$DB_NAME" -F c -b |
    age -r "$ENCRYPTION_PUB_KEY" -o "$TMP_FILE"

mv "$TMP_FILE" "$BACKUP_DIR/$FILENAME"
echo "Backup saved to $BACKUP_DIR/$FILENAME"

ARCHIVE="$BACKUP_DIR/$FILENAME"
par2create -q -n1 -r10 "$ARCHIVE.par2" "$ARCHIVE" >/dev/null
rm -f -- "$ARCHIVE.par2"
mv -- "$ARCHIVE".vol*.par2 "$ARCHIVE.par2"
echo "Recovery data saved to $ARCHIVE.par2"

"$SCRIPT_DIR/db-cleanup.sh" "$BACKUP_DIR"
