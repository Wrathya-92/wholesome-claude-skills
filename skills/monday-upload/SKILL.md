---
name: monday-upload
description: Upload files (images, PDFs, docs, videos, zips) to Monday.com items or update threads. Use when the user wants to attach a screenshot, PDF, image, or any file to a Monday item or comment — the official Monday MCP cannot do this because it lacks multipart upload support, so this skill wraps a curl-based bash script. Trigger phrases include "upload to Monday", "attach file to Monday item", "add screenshot to Monday task", "attach PDF to Monday update", "send image to Monday".
---

# Monday File Upload

Uploads any file to Monday.com via the REST file endpoint (multipart/form-data).
The Monday MCP server cannot do this, so this skill is the only path.

## Prerequisites

- Env var `MONDAY_API_TOKEN` must be set in the user's shell.
- If missing, ask the user for it and remind them to add `export MONDAY_API_TOKEN="..."` to `~/.zshrc`, `~/.bashrc`, or set it in PowerShell with `$env:MONDAY_API_TOKEN="..."`.
- `bash` must be available (Git Bash on Windows works fine).

## Two upload targets

**Files column on an item:**
```
bash ${CLAUDE_PLUGIN_ROOT}/upload.sh <item_id> <column_id> <file_path>
```

**Update / comment thread on an item:**
```
bash ${CLAUDE_PLUGIN_ROOT}/upload.sh --update <update_id> <file_path>
```

If the user does not know the column ID, default to `files1__1` (the most common Files column ID) and confirm. If they do not know the item or update ID, use the Monday MCP tools (`search`, `get_board_items_page`) to find it before running this script.

## Limits

- 500 MB max per file (Monday's hard cap on paid plans, lower on free).
- Blocked extensions: `.exe`, `.bat`, `.sh`, `.app`, `.dmg`, `.msi`, `.jar`, `.com` — zip them first.
- For unusual MIME types where curl auto-detection fails, append `;type=<mime>` to the curl `-F` flag in upload.sh.

## After upload

Echo back the returned asset ID from the JSON response and the item/update URL so the user can verify.

## Troubleshooting

- **401 Unauthorized** — token missing or wrong, check `echo $MONDAY_API_TOKEN`.
- **File too large** — confirm it is under 500 MB.
- **Empty response** — verify item/update/column IDs by searching first via the Monday MCP.
