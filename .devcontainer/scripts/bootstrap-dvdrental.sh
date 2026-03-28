#!/usr/bin/env bash
set -euo pipefail

DB_HOST="${PGHOST:-db}"
DB_PORT="${PGPORT:-5432}"
DB_USER="${POSTGRES_USER:-postgres}"
DB_PASS="${POSTGRES_PASSWORD:-}"
DB_NAME="dvdrental"

WORKSPACE_DIR="${WORKSPACE_DIR:-$(pwd)}"
ZIP_CANDIDATES=(
  "$WORKSPACE_DIR/data/dvdrental.zip"
  "$WORKSPACE_DIR/docs/data/dvdrental.zip"
)
TAR_CANDIDATES=(
  "$WORKSPACE_DIR/data/dvdrental.tar"
  "$WORKSPACE_DIR/docs/data/dvdrental.tar"
)

export PGPASSWORD="$DB_PASS"

wait_for_db() {
  local retries=60
  local i=1
  until pg_isready -h "$DB_HOST" -p "$DB_PORT" -U "$DB_USER" >/dev/null 2>&1; do
    if [ "$i" -ge "$retries" ]; then
      echo "PostgreSQL did not become ready in time."
      exit 1
    fi
    i=$((i + 1))
    sleep 2
  done
}

find_existing_file() {
  local candidate
  for candidate in "$@"; do
    if [ -f "$candidate" ]; then
      echo "$candidate"
      return 0
    fi
  done
  return 1
}

wait_for_db

echo "Ensuring database '$DB_NAME' exists..."
if ! psql -h "$DB_HOST" -p "$DB_PORT" -U "$DB_USER" -d postgres -tAc "SELECT 1 FROM pg_database WHERE datname='${DB_NAME}'" | grep -q 1; then
  createdb -h "$DB_HOST" -p "$DB_PORT" -U "$DB_USER" "$DB_NAME"
fi

zip_path="$(find_existing_file "${ZIP_CANDIDATES[@]}" || true)"
tar_path="$(find_existing_file "${TAR_CANDIDATES[@]}" || true)"

if [ -z "$tar_path" ] && [ -n "$zip_path" ]; then
  echo "Extracting dvdrental tar from zip: $zip_path"
  unzip -o "$zip_path" -d "$(dirname "$zip_path")"
  tar_path="$(find_existing_file "${TAR_CANDIDATES[@]}" || true)"
fi

if [ -z "$tar_path" ]; then
  echo "No dvdrental tar archive found. Skipping restore."
  exit 0
fi

if psql -h "$DB_HOST" -p "$DB_PORT" -U "$DB_USER" -d "$DB_NAME" -tAc "SELECT to_regclass('public.film') IS NOT NULL" | grep -q t; then
  echo "dvdrental appears to be already restored. Skipping restore."
  exit 0
fi

tmp_dir="$(mktemp -d)"
trap 'rm -rf "$tmp_dir"' EXIT

echo "Validating archive structure: $tar_path"
tar -xf "$tar_path" -C "$tmp_dir"
find "$tmp_dir" -name '._*' -delete

if [ ! -f "$tmp_dir/toc.dat" ]; then
  echo "Archive is missing toc.dat after extraction. Cannot restore with pg_restore."
  exit 1
fi

echo "Restoring dvdrental database with pg_restore..."
if ! pg_restore \
  --host "$DB_HOST" \
  --port "$DB_PORT" \
  --username "$DB_USER" \
  --no-password \
  --dbname "$DB_NAME" \
  --verbose \
  "$tar_path"; then
  echo "pg_restore failed; attempting SQL fallback restore from archive."

  if [ ! -f "$tmp_dir/restore.sql" ]; then
    echo "Fallback unavailable: restore.sql not found in archive."
    exit 1
  fi

  fallback_sql="$tmp_dir/restore.fallback.sql"
  sed \
    -e '/^DROP DATABASE /d' \
    -e '/^CREATE DATABASE /d' \
    -e '/^ALTER DATABASE /d' \
    -e '/^\\connect /d' \
    -e "s#\$\$PATH\$\$#$tmp_dir#g" \
    "$tmp_dir/restore.sql" > "$fallback_sql"

  echo "Recreating database for clean SQL restore..."
  dropdb -h "$DB_HOST" -p "$DB_PORT" -U "$DB_USER" --if-exists "$DB_NAME"
  createdb -h "$DB_HOST" -p "$DB_PORT" -U "$DB_USER" "$DB_NAME"

  psql \
    -h "$DB_HOST" \
    -p "$DB_PORT" \
    -U "$DB_USER" \
    -d "$DB_NAME" \
    -v ON_ERROR_STOP=1 \
    -f "$fallback_sql"
fi

echo "dvdrental restore completed."
