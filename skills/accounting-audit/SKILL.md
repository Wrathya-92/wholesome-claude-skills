---
name: accounting-audit
description: Run on-demand audits of Wholesome Story's Odoo accounting state — settlement reconciliation gaps, chart-of-accounts hygiene, BOM cost integrity, ad-spend miscategorization, refund-bsl bucket counts, and per-channel margin comparability. Reads from the Odoo MCP (read-only) or falls back to direct XML-RPC / SSH-tunneled SQL. Use when asked to "audit our COA", "find orphan settlement clearing lines", "list BOMs with zero cost components", "check if ads are in COGS", "show me refund classification gaps", "audit channel margins", or anything matching the recipes in `recipes/`.
---

# Accounting Audit Skill

On-demand auditor against Odoo 17 prod / staging. Reads only — never posts, never modifies. The output is always a structured findings report that Sebastian can take to Khristian or Shinghi, or use to drive the next implementation step.

The audits are grounded in the design memo (`projects/odoo/decision_memo_2026_05_07.md`) and the external research (`projects/odoo/research_accounting_automation_2026_05_07.md`). When something looks wrong, the skill quotes the relevant decision/research line so the operator can defend the call.

---

## ⚠️ Read-only contract

**Every recipe in this skill is read-only.** No `create`, `write`, `unlink`, `reconcile`, or `action_*` calls. If a finding requires a fix, the skill produces a *plan* (what to change, where, why) — the human runs it.

Why: the auditor builds trust by being safe to run anywhere. The moment it can mutate, every run requires a sign-off ceremony. The fix scripts live next door (`projects/odoo/`) and are explicitly opt-in.

---

## Connection paths (in priority order)

### Path A — Odoo MCP (preferred, when available)

Per `project_odoo_mcp.md`: read-only MCP at `odoo-mcp.wholesomestory.com` exposing `reader` role tools. Bearer token via env var `WSS_ODOO_MCP_TOKEN`. Points at staging first; flip to prod via `--target prod`.

**Verify availability:**
```bash
bash -c 'echo "len=${#WSS_ODOO_MCP_TOKEN}"'
```

If non-zero, the MCP path is configured. Use the MCP tools registered in the conversation when running recipes.

### Path B — Direct XML-RPC (fallback)

When the MCP is not live (current default as of 2026-05-07), use the Odoo XML-RPC endpoint with the `claude_readonly` user. Credentials in env vars:
- `WSS_ODOO_URL` (e.g. `http://35.197.4.26:8069` for staging, `http://34.11.146.229:8069` for prod)
- `WSS_ODOO_DB` (e.g. `staging_2026`)
- `WSS_ODOO_USER` (e.g. `claude_readonly`)
- `WSS_ODOO_PASSWORD`

Helper script: `recipes/_xmlrpc_helper.py` — run via `python recipes/_xmlrpc_helper.py <recipe_name>`.

### Path C — SSH-tunneled SQL (last resort, requires explicit user OK)

For audits that XML-RPC can't express efficiently (joins across many tables, large aggregations). The user must approve before opening the tunnel because direct SQL bypasses Odoo's ORM (cache risk, ACL bypass).

```bash
gcloud compute ssh staging-odoo --zone=<zone> -- -L 5433:localhost:5432
```
Then: `psql -h localhost -p 5433 -U odoo -d <db>`.

---

## Recipes

Each recipe lives in `recipes/<name>.md` with: question, query, interpretation, action template. List below; details in the `recipes/` folder.

### Settlement reconciliation
- **`settlement_pairing_audit`** — list [101402] in-transit lines with no [101403] sweep, and vice versa. Targets the ~$3.9M / 191K bsl residual (per Decision Memo §A2).
- **`refund_bsl_buckets`** — count unreconciled refund bsls split by classification (so_invoiced / so_to_invoice / no_so + reimbursement-coded / no_so + non-coded). Currently 842 unreconciled; should drop to <50 after Phase 1-4 implementation.
- **`fee_bucket_coverage`** — list every Amazon settlement event-type seen in the last 90 days and confirm each maps to a defined GL account. Flags any event-type posting to suspense.

### Chart of accounts hygiene
- **`coa_gap_audit`** — diff current chart of accounts against recommended structure (Decision Memo §B + Research §2.5). Flags missing buckets (e.g., no separate `6160 FBA Reimbursements`), and over-granularity (e.g., per-fee-type sub-accounts that should be analytic tags).
- **`ads_in_cogs_audit`** — find any 51xx (COGS) account that received a posting tagged with an advertising product/category/journal. Anti-Pattern #1 from research.
- **`trade_spend_in_opex_audit`** — find any 6xxx OpEx account that received slotting / MDF / co-op postings that should be contra-revenue (4120s) per GAAP presumption.

### Manufacturing / subcontracting
- **`bom_zero_cost_audit`** — list all `mrp.bom` records with at least one component priced at $0. Anti-Pattern #8 — silent FG undervaluation.
- **`bom_subcon_classification`** — categorize each subcon BOM as Type A / B / C based on component count + Resupply route + vendor pricelist tier. Cross-references against the canonical 3-template design (Decision Memo §B9).
- **`landed_cost_orphans`** — find inbound-freight bills that should have been allocated to a subcon picking but weren't (no LC record references them).
- **`negative_subcon_balance`** — list products at negative on-hand at the Subcontracting Location. Triggers cost-recompute spikes.

### Multi-channel
- **`channel_margin_compare`** — gross margin by channel, last full month, with ad burden and fee burden as % of revenue. Per-channel P&L draft.
- **`marketplace_facilitator_tax_check`** — confirm Amazon/Walmart/TikTok orders post tax to `2300` (passthrough), Shopify orders post to `2310` (self-collected). Flags any mis-routed.
- **`aggregator_revenue_classification`** — confirm iHerb/Vitacost/Target+/Faire orders post to wholesale revenue (4600s), not retail revenue (4100-4500s).

### Operational backlog
- **`fba_writeoff_cadence`** — confirm there's a monthly inventory write-off entry from the FBA Inventory Adjustment Report. Anti-Pattern #7 (Q4 surprise).
- **`stuck_pickings_audit`** — list pickings stuck > 30 days, broken down by warehouse + intentional-vs-real (intentional = recent PO/MO/picking; real = historical mismatch).
- **`vendor_bill_backlog`** — list raw-material vendors with unreconciled wires > posted bills (the IMN / Fifth Nutra pattern from `FINDINGS.md`).

---

## Recipe execution pattern

Every recipe follows this pattern:

```
1. Verify the connection path (env vars + reachability).
2. Run the query (XML-RPC `search_read` / SQL / MCP tool).
3. Apply the recipe's interpretation rules to the raw result.
4. Produce a structured findings report:
     - Summary: 1-line top finding
     - Counts: how many items in each bucket
     - Top examples (15 max) for human review
     - Recommended next action (link to fix script if one exists, or note that none does yet)
     - Cross-references (decision memo §, research §, anti-pattern #)
5. NEVER write to disk unless the user explicitly asks. Default: console output only.
```

Recipes that produce large lists must paginate or compress (head/tail style). The findings report should fit in a single Slack/Monday post unless the user asks for the full dump.

---

## Adding a new recipe

1. Create `recipes/<name>.md` with the standard template (see existing recipes).
2. The template requires: **Question**, **Query**, **Interpretation**, **Action template**, **Cross-references**.
3. If the recipe needs SQL or non-trivial XML-RPC, drop a sibling `recipes/<name>.sql` or `recipes/<name>.py`.
4. Add the recipe to the section list above.
5. Test on staging first; only flip to prod after the operator confirms.

The recipe set should grow organically — every time a question keeps coming up ("how many X are stuck?"), promote it to a recipe. Don't pre-build for hypothetical questions.

---

## Output style

When invoked, the skill should:
- State which recipe(s) it's running and which environment (staging / prod).
- Show a one-line summary first, then details on demand.
- Flag CONFIDENT findings (industry-backed) vs GRAY-AREA (judgment calls — surface to Khristian/Shinghi).
- Always end with: "Want me to draft a fix script for this, or is this just for reporting?"

---

## Cross-references

- Design memo: `projects/odoo/decision_memo_2026_05_07.md`
- External research: `projects/odoo/research_accounting_automation_2026_05_07.md`
- Local state audit: `projects/odoo/state_audit_2026_05_07.md`
- Odoo MCP project: memory `project_odoo_mcp.md`
- wss_amazon TODO: `projects/Odoo-Stage2026/custom_addons/wss_amazon/TODO_v17.0.4.0.0.md`

---

## Limits

- Read-only. If you need to mutate, drop the auditor and write a separate fix script in `projects/odoo/`.
- No PII export. The auditor returns counts + IDs + GL codes, never customer names/emails/addresses.
- No prod writes ever. Even if a fix is "obvious" — surface it as a recommendation and let the human run the fix script with their own commit trail.
