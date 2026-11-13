#!/usr/bin/env bash
# Apply Firebase Storage CORS for Flutter web uploads (direct putData path).
# Callable uploadIdentityImage does not need this; keep for native/direct SDK use.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
CORS_FILE="$ROOT/storage-cors.json"
BUCKET="${1:-gs://gudgide.firebasestorage.app}"

echo "Setting CORS on $BUCKET from $CORS_FILE"
gcloud storage buckets update "$BUCKET" --cors-file="$CORS_FILE" --project=gudgide
gcloud storage buckets describe "$BUCKET" --format="json(cors)" --project=gudgide
echo "Done."
