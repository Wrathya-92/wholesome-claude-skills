# Wholesome Claude Skills

Shared library of [Claude Code](https://claude.com/code) skills used across the Wholesome Story team.

Skills extend Claude Code with reusable workflows the model auto-invokes when you ask in natural language. No need to remember commands.

## Currently available

| Skill | What it does |
|---|---|
| [`monday-upload`](skills/monday-upload/SKILL.md) | Upload files (images, PDFs, docs) to Monday.com items or update threads — fills the gap left by the Monday MCP, which cannot do multipart uploads. |
| [`accounting-audit`](skills/accounting-audit/SKILL.md) | Read-only auditor for Wholesome Story's Odoo accounting state. On-demand recipes for settlement reconciliation gaps, chart-of-accounts hygiene, BOM cost integrity, ad-spend miscategorization, and per-channel margin comparability. Wraps the Odoo MCP / XML-RPC. |

## Install

See **[INSTALL.md](INSTALL.md)** for the no-GitHub-account install path. Most teammates can install in under 2 minutes by downloading a ZIP.

## Contributing

To add a new skill, create a folder under `skills/<skill-name>/` with at minimum a `SKILL.md` containing:

```markdown
---
name: <skill-name>
description: <one-paragraph description that includes natural-language trigger phrases — this is what makes Claude auto-invoke the skill>
---

# Skill body — instructions for Claude
```

Bundle any helper scripts in the same folder. Reference them via `${CLAUDE_PLUGIN_ROOT}/<file>`. Keep secrets (API tokens) out of the repo — require them as env vars instead.

## Maintainer

Sebastian Carvajal — sebastian@wholesomestory.com
