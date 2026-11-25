#!/usr/bin/env bash
# Publish tool/app-update.json, the rule the app checks at launch:
#   a build below minBuild is blocked until the reader updates;
#   a build below latestBuild gets a reminder they can put off.
#
# Raise a number only once that build is live for everyone on that store
# (a Play staged rollout at 100%). Otherwise readers are told to install an
# update they can't get yet.
#
# Usage: tool/publish_app_update.sh [--dry-run]
set -euo pipefail
cd "$(dirname "$0")/.."

python3 -I - <<'PY'
import json

policy = json.load(open("tool/app-update.json"))
for platform in ("ios", "android"):
    entry = policy[platform]
    low, high = entry["minBuild"], entry["latestBuild"]
    if type(low) is not int or type(high) is not int or low < 0 or low > high:
        raise SystemExit(f"✗ {platform}: need 0 <= minBuild <= latestBuild, whole numbers")
    print(f"  {platform}: block below {low}, remind below {high}")
PY

if [[ "${1:-}" == "--dry-run" ]]; then
  echo "→ dry run: would upload tool/app-update.json to app/update.json"
  exit 0
fi

# no-cache: phones must see a change at once, as with content/latest.json.
rclone copyto tool/app-update.json r2:long-ky-content/app/update.json \
  --header-upload "Cache-Control: no-cache" \
  --s3-no-check-bucket

echo "✓ published the app update policy"
