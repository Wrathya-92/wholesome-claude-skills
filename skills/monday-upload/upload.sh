#!/usr/bin/env bash
# Usage:
#   upload.sh <item_id> <column_id> <file_path>          → attach to item Files column
#   upload.sh --update <update_id> <file_path>           → attach to an update/comment
set -e

if [ -z "$MONDAY_API_TOKEN" ]; then
  echo "ERROR: MONDAY_API_TOKEN environment variable is not set." >&2
  echo "Add: export MONDAY_API_TOKEN=\"<your_token>\" to ~/.zshrc or ~/.bashrc" >&2
  exit 1
fi

if [ "$1" = "--update" ]; then
  UPDATE_ID=$2
  FILE=$3
  if [ -z "$UPDATE_ID" ] || [ -z "$FILE" ]; then
    echo "Usage: upload.sh --update <update_id> <file_path>" >&2
    exit 1
  fi
  if [ ! -f "$FILE" ]; then
    echo "ERROR: File not found: $FILE" >&2
    exit 1
  fi
  curl -s -X POST https://api.monday.com/v2/file \
    -H "Authorization: $MONDAY_API_TOKEN" \
    -F "query=mutation (\$file: File!, \$updateId: ID!) { add_file_to_update(update_id: \$updateId, file: \$file) { id } }" \
    -F "variables={\"updateId\":\"$UPDATE_ID\"}" \
    -F "map={\"image\":\"variables.file\"}" \
    -F "image=@$FILE"
else
  ITEM_ID=$1
  COLUMN_ID=$2
  FILE=$3
  if [ -z "$ITEM_ID" ] || [ -z "$COLUMN_ID" ] || [ -z "$FILE" ]; then
    echo "Usage: upload.sh <item_id> <column_id> <file_path>" >&2
    exit 1
  fi
  if [ ! -f "$FILE" ]; then
    echo "ERROR: File not found: $FILE" >&2
    exit 1
  fi
  curl -s -X POST https://api.monday.com/v2/file \
    -H "Authorization: $MONDAY_API_TOKEN" \
    -F "query=mutation (\$file: File!, \$itemId: ID!, \$columnId: String!) { add_file_to_column(item_id: \$itemId, column_id: \$columnId, file: \$file) { id } }" \
    -F "variables={\"itemId\":\"$ITEM_ID\",\"columnId\":\"$COLUMN_ID\"}" \
    -F "map={\"image\":\"variables.file\"}" \
    -F "image=@$FILE"
fi

echo
