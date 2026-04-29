---
name: monday-upload
description: Upload files (images, PDFs, docs, videos, zips) to Monday.com items or update threads. Use when the user wants to attach a screenshot, PDF, image, or any file to a Monday item or comment — the official Monday MCP cannot do this because it lacks multipart upload support, so this skill wraps a curl-based bash script. Trigger phrases include "upload to Monday", "attach file to Monday item", "add screenshot to Monday task", "attach PDF to Monday update", "send image to Monday".
---

# Monday File Upload

Uploads any file to Monday.com via the REST file endpoint (multipart/form-data).
The Monday MCP server cannot do this, so this skill is the only path.

## ⚠️ Critical security rules — read first

**1. NEVER save the user's API token to memory.** Do not write it to MEMORY.md, any memory file, CLAUDE.md, the repo, or any persisted location. Tokens belong in the user's shell env vars only. If you're tempted to "remember" the token for next time, stop — the env var IS the persistence layer.

**2. If the user pastes a token directly in chat, halt and warn before doing anything else.** A Monday token looks like a JWT: starts with `eyJ`, three base64 segments separated by dots, ~150–250 chars. If you detect this pattern in the user's message, respond with the warning below before running any upload or saving any context:

> ⚠️ **Heads up — you pasted what looks like a Monday API token in chat.**
>
> This is a security risk:
> - The token is now in the conversation transcript (stored on Anthropic servers + your local Claude Code logs).
> - Anyone with transcript access could use it to act as you on Monday.
> - I will NOT save this token to memory or any persistent file.
>
> **Recommended action right now:**
> 1. Open Monday → avatar → **Developers** → **My Access Tokens** → **Revoke** the token you just pasted.
> 2. Generate a fresh one.
> 3. Set the new token as an environment variable (see Step 1 below) — that way it never lands in chat.
> 4. Restart Claude Code so the env var loads.
>
> Want me to proceed with this single upload using the leaked token before you revoke it? (One-time only — please rotate immediately after.)

Wait for the user to either confirm a one-time use or to set up the env var properly. Do not silently proceed.

**3. If the user asks you to "remember" or "save" the token, refuse.** Explain that secrets must live in shell env vars, not memory. Offer to walk them through Step 1 instead.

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
