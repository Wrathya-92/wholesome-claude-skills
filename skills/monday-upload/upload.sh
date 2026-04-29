#!/usr/bin/env bash
# Usage:
#   upload.sh <item_id> <column_id> <file_path>          → attach to item Files column
#   upload.sh --update <update_id> <file_path>           → attach to an update/comment
set -e

if [ -z "$MONDAY_API_TOKEN" ]; then
  echo "ERROR: MONDAY_API_TOKEN environment variable is not set." >&2
  echo "" >&2
  echo "First-time setup (one-time):" >&2
  echo "  1. Get a token: monday.com → avatar → Developers → My Access Tokens → Show" >&2
  echo "  2. Set it persistently:" >&2
  echo "     macOS (zsh):   echo 'export MONDAY_API_TOKEN=\"<token>\"' >> ~/.zshrc && source ~/.zshrc" >&2
  echo "     Linux (bash):  echo 'export MONDAY_API_TOKEN=\"<token>\"' >> ~/.bashrc && source ~/.bashrc" >&2
  echo "     Windows (PS):  [System.Environment]::SetEnvironmentVariable('MONDAY_API_TOKEN','<token>','User')" >&2
  echo "  3. Restart Claude Code, then retry." >&2
  echo "" >&2
  echo "See SKILL.md for the full walk-through." >&2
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
