#!/usr/bin/env bash
set -euo pipefail

TS="$(date +%Y%m%d_%H%M%S)"
OUT="$HOME/cinnamon_tune_backup_$TS"
mkdir -p "$OUT"

echo "Saving current settings to: $OUT"

backup_key() {
  local schema="$1"
  local key="$2"
  {
    echo "SCHEMA=$schema"
    echo "KEY=$key"
    echo -n "VALUE="
    gsettings get "$schema" "$key" 2>/dev/null || echo "UNREADABLE"
  } > "$OUT/${schema//./_}__${key}.txt"
}

safe_get() {
  local schema="$1"
  local key="$2"
  printf "%-55s : " "$schema $key"
  gsettings get "$schema" "$key" 2>/dev/null || echo "UNREADABLE"
}

echo
echo "=== BACKING UP CURRENT VALUES ==="
backup_key org.cinnamon.muffin experimental-features
backup_key org.cinnamon.desktop.interface enable-animations
backup_key org.cinnamon desktop-effects
backup_key org.cinnamon.muffin desktop-effects
backup_key org.cinnamon.muffin edge-tiling
backup_key org.cinnamon.muffin attach-modal-dialogs
backup_key org.cinnamon.muffin workspaces-only-on-primary
backup_key org.cinnamon.settings-daemon.plugins.xsettings overrides

echo
echo "=== CURRENT VALUES BEFORE CHANGES ==="
safe_get org.cinnamon.muffin experimental-features
safe_get org.cinnamon.desktop.interface enable-animations
safe_get org.cinnamon desktop-effects
safe_get org.cinnamon.muffin desktop-effects
safe_get org.cinnamon.muffin edge-tiling
safe_get org.cinnamon.muffin attach-modal-dialogs
safe_get org.cinnamon.muffin workspaces-only-on-primary
safe_get org.cinnamon.settings-daemon.plugins.xsettings overrides

echo
echo "=== APPLYING CHANGES ==="

# 1) Disable experimental display features entirely
gsettings set org.cinnamon.muffin experimental-features "[]"

# 2) Reduce animations
if gsettings writable org.cinnamon.desktop.interface enable-animations >/dev/null 2>&1; then
  gsettings set org.cinnamon.desktop.interface enable-animations false || true
fi

# 3) Reduce desktop effects if these keys exist on this Mint version
if gsettings writable org.cinnamon desktop-effects >/dev/null 2>&1; then
  gsettings set org.cinnamon desktop-effects false || true
fi

if gsettings writable org.cinnamon.muffin desktop-effects >/dev/null 2>&1; then
  gsettings set org.cinnamon.muffin desktop-effects false || true
fi

# 4) Optional: reduce a couple of extra compositor niceties
if gsettings writable org.cinnamon.muffin attach-modal-dialogs >/dev/null 2>&1; then
  gsettings set org.cinnamon.muffin attach-modal-dialogs false || true
fi

echo
echo "=== VALUES AFTER CHANGES ==="
safe_get org.cinnamon.muffin experimental-features
safe_get org.cinnamon.desktop.interface enable-animations
safe_get org.cinnamon desktop-effects
safe_get org.cinnamon.muffin desktop-effects
safe_get org.cinnamon.muffin edge-tiling
safe_get org.cinnamon.muffin attach-modal-dialogs
safe_get org.cinnamon.muffin workspaces-only-on-primary
safe_get org.cinnamon.settings-daemon.plugins.xsettings overrides

echo
echo "=== RESTARTING CINNAMON ==="
echo "Your screen may flicker for a moment."

if command -v cinnamon >/dev/null 2>&1; then
  nohup cinnamon --replace >/dev/null 2>&1 &
  sleep 5
fi

echo
echo "Done."
echo "Backup folder: $OUT"
