#!/usr/bin/env bash
set -euo pipefail

DB_HOST="${PGHOST:-db}"
DB_PORT="${PGPORT:-5432}"
DB_USER="${POSTGRES_USER:-postgres}"
DB_PASS="${POSTGRES_PASSWORD:-${PGPASSWORD:-}}"
DB_NAME="${BOOTSTRAP_DB_NAME:-${POSTGRES_DB:-}}"

if [ -z "$DB_NAME" ]; then
  echo "BOOTSTRAP_DB_NAME (or POSTGRES_DB) must be set."
  exit 1
fi

WORKSPACE_DIR="${WORKSPACE_DIR:-$(pwd)}"
ZIP_CANDIDATES=(
  "$WORKSPACE_DIR/data/${DB_NAME}.zip"
)
TAR_CANDIDATES=(
  "$WORKSPACE_DIR/data/${DB_NAME}.tar"
)

export PGPASSWORD="$DB_PASS"

tmp_dir=""
delete_tar_on_exit=false

cleanup_on_exit() {
  if [ -n "$tmp_dir" ] && [ -d "$tmp_dir" ]; then
    rm -rf "$tmp_dir"
  fi

  if [ "$delete_tar_on_exit" = true ] && [ -n "${tar_path:-}" ] && [ -f "$tar_path" ]; then
    echo "Deleting archive: $tar_path"
    rm -f "$tar_path"
  fi
}

trap cleanup_on_exit EXIT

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

# Explicit dependencies check
for cmd in unzip tar pg_restore psql sha256sum awk sed grep; do
  if ! command -v "$cmd" >/dev/null 2>&1; then
    echo "Error: $cmd is not installed."
    exit 1
  fi
done

wait_for_db

echo "Ensuring database '$DB_NAME' exists..."
if ! psql -h "$DB_HOST" -p "$DB_PORT" -U "$DB_USER" -d postgres -tAc "SELECT 1 FROM pg_database WHERE datname='${DB_NAME}'" | grep -q 1; then
  createdb -h "$DB_HOST" -p "$DB_PORT" -U "$DB_USER" "$DB_NAME"
fi

db_has_user_tables() {
  psql -h "$DB_HOST" -p "$DB_PORT" -U "$DB_USER" -d "$DB_NAME" -tAc "
    SELECT EXISTS (
      SELECT 1
      FROM pg_class c
      JOIN pg_namespace n ON n.oid = c.relnamespace
      WHERE c.relkind IN ('r', 'p')
        AND n.nspname NOT IN ('pg_catalog', 'information_schema', 'pg_toast')
        AND n.nspname NOT LIKE 'pg_temp_%'
    )
  "
}

if db_has_user_tables | grep -q t; then
  echo "Database '$DB_NAME' already contains user tables. Skipping extraction and restore."
  exit 0
fi

zip_path="$(find_existing_file "${ZIP_CANDIDATES[@]}" || true)"
tar_path="$(find_existing_file "${TAR_CANDIDATES[@]}" || true)"

if [ -n "$zip_path" ]; then
  if [ -f "${zip_path}.sha256" ]; then
    EXPECTED_ZIP_SHA256="$(awk '{print $1}' "${zip_path}.sha256")"
  else
    EXPECTED_ZIP_SHA256="${EXPECTED_ZIP_SHA256:-832f1ff0daa38ed4a842d8fd78e5dd05e5a6c363d4115914f95bb3cc4ddd0e97}"
  fi

  echo "Validating checksum for $zip_path..."
  actual_sha256=$(sha256sum "$zip_path" | awk '{print $1}')
  if [ "$actual_sha256" != "$EXPECTED_ZIP_SHA256" ]; then
    echo "Checksum mismatch for $zip_path!"
    echo "Expected: $EXPECTED_ZIP_SHA256"
    echo "Actual:   $actual_sha256"
    exit 1
  fi
  echo "Checksum verified."
fi

if [ -z "$tar_path" ] && [ -n "$zip_path" ]; then
  echo "Extracting ${DB_NAME} tar from zip: $zip_path"
  unzip -o "$zip_path" -d "$(dirname "$zip_path")"
  tar_path="$(find_existing_file "${TAR_CANDIDATES[@]}" || true)"
fi

if [ -z "$tar_path" ]; then
  echo "No ${DB_NAME} tar archive found. Skipping restore."
  exit 0
fi

tmp_dir="$(mktemp -d)"

echo "Validating archive structure: $tar_path"
tar -xf "$tar_path" -C "$tmp_dir"
find "$tmp_dir" -name '._*' -delete

if [ ! -f "$tmp_dir/toc.dat" ]; then
  echo "Archive is missing toc.dat after extraction. Cannot restore with pg_restore."
  exit 1
fi

echo "Restoring ${DB_NAME} database with pg_restore..."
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

echo "Verifying restored content in '$DB_NAME'..."
if db_has_user_tables | grep -q t; then
  echo "Restore verification succeeded: user tables are present in '$DB_NAME'."
  delete_tar_on_exit=true
  echo "${DB_NAME} restore completed."
else
  echo "Restore verification failed: no user tables found in '$DB_NAME'. Keeping archive: $tar_path"
  exit 1
fi