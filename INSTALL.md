# Install Wholesome Claude Skills

You do **not** need a GitHub account, Git, or GitHub Desktop. Just a browser.

## What you need

- [Claude Code](https://claude.com/code) installed on your machine.
- A web browser.

## Steps

1. **Download the latest skills bundle:**
   👉 https://github.com/Wrathya-92/wholesome-claude-skills/archive/refs/heads/main.zip

2. **Unzip the downloaded file.** You'll get a folder named `wholesome-claude-skills-main/`.

3. **Open the `skills/` folder inside it.** You'll see one folder per skill (e.g. `monday-upload/`).

4. **Copy each skill folder into your Claude Code skills directory:**
   - **Mac / Linux:** `~/.claude/skills/`
   - **Windows:** `C:\Users\<your-username>\.claude\skills\`

   If the `skills` folder doesn't exist there, create it first.

5. **Set up any required environment variables** for the skills you installed.

   For `monday-upload` you need a Monday API token. Ask Sebastian for it, then:

   - **Mac / Linux** (in Terminal):
     ```bash
     echo 'export MONDAY_API_TOKEN="<token>"' >> ~/.zshrc
     source ~/.zshrc
     ```
   - **Windows** (in PowerShell, run as your user):
     ```powershell
     [System.Environment]::SetEnvironmentVariable('MONDAY_API_TOKEN','<token>','User')
     ```
     Then restart your terminal.

6. **Restart Claude Code.** The new skills load automatically.

7. **Try it.** Say something like:
   > "Upload `~/Downloads/screenshot.png` to Monday item 11882429872 in the Files column."

   Claude should auto-invoke the `monday-upload` skill.

## Updating later

Just download the ZIP again and overwrite the folders. That's it — no Git, no merge conflicts.

## Troubleshooting

- **Claude doesn't seem to know about the skill.** Restart Claude Code. Verify the `SKILL.md` file is at `~/.claude/skills/<skill-name>/SKILL.md` (not nested deeper).
- **`MONDAY_API_TOKEN not set` error.** Open a new terminal after setting the env var, then restart Claude Code.
- **Anything else.** Ping Sebastian.
