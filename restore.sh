#!/usr/bin/env bash
set -euo pipefail

if [ $# -ne 1 ]; then
  echo "Usage: $0 /path/to/cinnamon_tune_backup_YYYYMMDD_HHMMSS"
  exit 1
fi

DIR="$1"
[ -d "$DIR" ] || { echo "Backup directory not found: $DIR"; exit 1; }

restore_key() {
  local file="$1"
  local schema key value

  schema="$(grep '^SCHEMA=' "$file" | cut -d= -f2-)"
  key="$(grep '^KEY=' "$file" | cut -d= -f2-)"
  value="$(grep '^VALUE=' "$file" | cut -d= -f2-)"

  if [ "$value" = "UNREADABLE" ]; then
    echo "Skipping unreadable key: $schema $key"
    return 0
  fi

  echo "Restoring: $schema $key = $value"
  gsettings set "$schema" "$key" "$value" || true
}

for f in "$DIR"/*.txt; do
  [ -f "$f" ] || continue
  restore_key "$f"
done

echo
echo "Restarting Cinnamon..."
nohup cinnamon --replace >/dev/null 2>&1 &
sleep 5
echo "Done."