#!/usr/bin/env bash
# Recover from Flutter wireless iOS launch failures
# (CONFIGURATION_BUILD_DIR timeout / locked device / hung Xcode automation).
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

DEVICE_ID="${1:-00008030-000D35E202D1802E}"
BUNDLE_ID="${2:-com.gudgide.gudgide}"

echo "==> Quitting hung Xcode (safe if already closed)"
killall Xcode 2>/dev/null || true
sleep 1

echo "==> Device lock / connectivity check"
if xcrun devicectl device info lockState --device "$DEVICE_ID"; then
  :
else
  echo "WARN: could not read lock state — unlock the phone and keep it awake." >&2
fi

# CoreDevice refuses launch while the screen is locked; probe with a no-op launch.
# A Locked denial here is the usual root cause of CONFIGURATION_BUILD_DIR timeouts.
if xcrun devicectl device process launch --device "$DEVICE_ID" --terminate-existing "$BUNDLE_ID" >/tmp/gudgide-ios-launch-probe.txt 2>&1; then
  echo "==> Launch probe OK (device unlocked)"
else
  if rg -q 'Locked|not, or could not be, unlocked' /tmp/gudgide-ios-launch-probe.txt; then
    echo "ERROR: Tangarine Ltd (or target device) is LOCKED." >&2
    echo "Unlock with Face ID/passcode, keep the screen on, then re-run:" >&2
    echo "  $0 $DEVICE_ID" >&2
    exit 2
  fi
  echo "WARN: launch probe failed (app may not be installed yet). Continuing." >&2
  cat /tmp/gudgide-ios-launch-probe.txt >&2 || true
fi

echo "==> flutter run -d $DEVICE_ID"
exec flutter run -d "$DEVICE_ID"
