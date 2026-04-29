---
name: monday-upload
description: Upload files (images, PDFs, docs, videos, zips) to Monday.com items or update threads. Use when the user wants to attach a screenshot, PDF, image, or any file to a Monday item or comment — the official Monday MCP cannot do this because it lacks multipart upload support, so this skill wraps a curl-based bash script. Trigger phrases include "upload to Monday", "attach file to Monday item", "add screenshot to Monday task", "attach PDF to Monday update", "send image to Monday".
---

# Monday File Upload

Uploads any file to Monday.com via the REST file endpoint (multipart/form-data).
The Monday MCP server cannot do this, so this skill is the only path.

## STEP 1 — Verify the API token is set (do this BEFORE attempting upload)

The script depends on the `MONDAY_API_TOKEN` environment variable. **Check it first** by running:

```bash
bash -c 'echo "len=${#MONDAY_API_TOKEN}"'
```

If the length is `0`, the token is not set. **Stop and walk the user through first-time setup** using the section below. Do not attempt the upload until the token is confirmed present.

### First-time setup — guide the user through these steps

Tell the user (verbatim is fine):

> To use this skill, you need a Monday.com personal API token. It's a one-time setup. Here's how:
>
> **1. Get your token from Monday.com**
> - Open https://monday.com and log in.
> - Click your avatar (top-right corner).
> - Click **Developers** → **My Access Tokens** → **Show** (or **Generate**).
> - Copy the token (starts with `eyJ...`).
>
> **2. Set it as a persistent environment variable**
>
> Pick the command for your OS:
>
> **macOS (zsh — default shell):**
> ```bash
> echo 'export MONDAY_API_TOKEN="<paste_token_here>"' >> ~/.zshrc
> source ~/.zshrc
> ```
>
> **macOS / Linux (bash):**
> ```bash
> echo 'export MONDAY_API_TOKEN="<paste_token_here>"' >> ~/.bashrc
> source ~/.bashrc
> ```
>
> **Windows (PowerShell — run as your user, not admin):**
> ```powershell
> [System.Environment]::SetEnvironmentVariable('MONDAY_API_TOKEN','<paste_token_here>','User')
> ```
> Then close and reopen the terminal.
>
> **3. Restart Claude Code** so it picks up the new env var.
>
> **4. Tell me to retry the upload.**
>
> Note: never paste the token directly into the chat — it ends up in transcripts. Setting it as an env var keeps it private to your machine.

After the user confirms they've done this, re-check with the same `echo "len=${#MONDAY_API_TOKEN}"` command. If still 0, ask them whether they restarted the terminal/Claude Code session.

## STEP 2 — Run the upload

Two targets are supported.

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

- **`MONDAY_API_TOKEN not set`** — go back to Step 1 and walk the user through setup again. Most often the user set the env var but did not restart Claude Code or open a fresh terminal.
- **401 Unauthorized** — token is set but invalid or revoked. User should regenerate at Monday → avatar → Developers → My Access Tokens.
- **File too large** — confirm it is under 500 MB.
- **Empty response** — verify item/update/column IDs by searching first via the Monday MCP.
- **Token leaked in chat** — instruct the user to revoke the exposed token at Monday → Developers → My Access Tokens, generate a fresh one, and follow Step 1's env-var route this time.
