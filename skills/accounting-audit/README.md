# Accounting Audit Skill — Quick Reference

## What this is

Read-only auditor for Wholesome Story's Odoo 17 accounting state. Scaffolded 2026-05-07. Lives at `wholesome-claude-skills/skills/accounting-audit/`.

## Why it exists

We were waiting on Khristian for design decisions and on ad-hoc scripts for state checks. The auditor inverts both:
- For state checks: a recipe per question, runnable on demand, output is structured findings
- For design decisions: each recipe quotes the relevant decision memo line, so when something looks wrong we can defend the call instead of asking

## How to use

When the operator (Sebastian or another team member) says any of these:
- "audit our COA"
- "find orphan settlement clearing lines"
- "list BOMs with zero cost components"
- "check if ads are in COGS"
- "show me refund classification gaps"
- "audit channel margins"

→ Claude invokes the skill, runs the recipe(s), produces a findings report. Recipes never mutate.

## Recipes (2026-05-07 starter set)

| Recipe | Targets |
|---|---|
| `settlement_pairing_audit` | $3.9M / 191K bsl residual (Decision Memo §A2) |
| `refund_bsl_buckets` | 842 unreconciled refunds split (Decision Memo §A1, §A3, §B4) |
| `bom_zero_cost_audit` | Anti-Pattern #8 — silent FG undervaluation |
| `ads_in_cogs_audit` | Anti-Pattern #1 — distorted margin comparability |
| `coa_gap_audit` | Diff current COA vs Decision Memo §B recommended |
| `channel_margin_compare` | Per-channel P&L draft (Decision Memo §C1) |

Recipes that are listed in the SKILL.md but not yet implemented: `fee_bucket_coverage`, `trade_spend_in_opex_audit`, `bom_subcon_classification`, `landed_cost_orphans`, `negative_subcon_balance`, `marketplace_facilitator_tax_check`, `aggregator_revenue_classification`, `fba_writeoff_cadence`, `stuck_pickings_audit`, `vendor_bill_backlog`. Stub them in as the operator hits each question.

## Connection

Three paths in priority order (see SKILL.md for details):
1. **Odoo MCP** (preferred — when `WSS_ODOO_MCP_TOKEN` is set)
2. **Direct XML-RPC** (current default — `WSS_ODOO_URL` + `WSS_ODOO_DB` + `WSS_ODOO_USER` + `WSS_ODOO_PASSWORD`)
3. **SSH-tunneled SQL** (last resort, requires explicit operator OK)

Smoke-test the XML-RPC path:
```bash
python wholesome-claude-skills/skills/accounting-audit/recipes/_xmlrpc_helper.py
```

## What's NOT here

- Fix scripts — those live in `projects/odoo/scripts/` (none committed yet; write them when needed). The auditor only reports.
- Per-bsl prod actions — never. The skill cannot post, reconcile, write, or unlink.
- Custom dashboards — `wss_inventory_report` is the dashboard module; this is a CLI/conversational auditor.

## Cross-references

- Design memo: `projects/odoo/decision_memo_2026_05_07.md`
- Research: `projects/odoo/research_accounting_automation_2026_05_07.md`
- Local state audit: `projects/odoo/state_audit_2026_05_07.md`
- Memory: `project_odoo_mcp.md` (for MCP wiring)
