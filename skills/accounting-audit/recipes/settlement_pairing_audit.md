# Recipe — Settlement Pairing Audit

## Question

For every Amazon settlement bsl posted to `[101402] AMUS-In-Transit`, is there a matching sweep entry to `[101403] AMUS-Cleared`? And for every `[101403]` line, is there an originating `[101402]`? Targets the ~$3.9M / 191K bsl residual flagged in Decision Memo §A2.

## Query — XML-RPC (preferred)

```python
# Pseudocode for execute_kw call
domain_in_transit = [
    ('account_id.code', '=', '101402'),
    ('full_reconcile_id', '=', False),
    ('date', '>=', '2025-01-01'),  # scope-locked per memory
]
in_transit = models.execute_kw(db, uid, pwd,
    'account.move.line', 'search_read',
    [domain_in_transit],
    {'fields': ['id', 'date', 'name', 'debit', 'credit', 'partner_id', 'move_id', 'matching_number']})

domain_cleared = [
    ('account_id.code', '=', '101403'),
    ('full_reconcile_id', '=', False),
    ('date', '>=', '2025-01-01'),
]
cleared = models.execute_kw(...)  # same shape
```

Then in Python: index both by `matching_number` (Odoo's reconciliation handle when partial). Lines without a matching_number AND without full_reconcile_id are orphans.

## Query — SQL (fallback for large datasets)

```sql
-- All [101402] lines without a paired [101403] sweep
SELECT
    aml.id,
    aml.date,
    aml.name,
    aml.debit,
    aml.credit,
    aml.partner_id,
    rp.name AS partner_name,
    aml.full_reconcile_id,
    aml.matching_number
FROM account_move_line aml
JOIN account_account aa ON aa.id = aml.account_id
LEFT JOIN res_partner rp ON rp.id = aml.partner_id
WHERE aa.code = '101402'
  AND aml.date >= '2025-01-01'
  AND aml.full_reconcile_id IS NULL
ORDER BY aml.date DESC;
```

Repeat for `'101403'`.

## Interpretation

| Bucket | Meaning | Action |
|---|---|---|
| [101402] orphan, [101403] orphan, same partner + amount + date ±2 days | Pair never reconciled — likely just needs a manual reconcile | Surface to Khristian for bulk reconcile |
| [101402] orphan, no matching [101403] | Settlement period accrued but payout never posted | Investigate: is the payout missing, or did it land in a different account? |
| [101403] orphan, no matching [101402] | Payout landed but no settlement-period accrual was created | Investigate: settlement report failed to post? |
| Reconciled [101402] + reconciled [101403] but in different reconcile groups | False positive — already reconciled to a third entry | Skip |

## Output format

```
Settlement Pairing Audit — staging — 2026-05-07
═══════════════════════════════════════════════
[101402] In-Transit unreconciled: <N> lines, $<X> total
[101403] Cleared unreconciled: <M> lines, $<Y> total

Likely-pairable orphans (same partner ± amount ± date 2d): <K> pairs, $<Z>
Unpaired [101402]: <P> lines, $<Q>  ← needs investigation
Unpaired [101403]: <R> lines, $<S>  ← needs investigation

Top 15 likely-pairable orphans:
  date         partner             amount         in_transit_id   cleared_id
  -----------  ------------------  -------------  --------------  -----------
  2025-04-22   Amazon Services US  $234,567.89    aml-12345       aml-67890
  ...

Recommended next: bulk_reconciliation_manager wizard with the K pairs above.
                  Cross-ref Decision Memo §A2.
```

## Action template

If the operator approves, the next step is a fix script (NOT in this skill, lives in `projects/odoo/`):

```python
# fix_script_settlement_pairing.py — separate file, manual run, NEVER in audit skill
# 1. Take the orphan-pair list as input
# 2. For each pair: aml_in_transit + aml_cleared = (in_transit_line + cleared_line).reconcile()
# 3. Log every reconcile to a journal entry note
# 4. Dry-run first
```

## Cross-references

- Decision Memo §A2 — AMUS [101402]/[101403] residual ($3.9M / 191K bsls)
- Research §2.4 — Dual-clearing model recommendation
- Research §2.10 #6 — Audit log / re-process pattern
- Memory `project_wss_amazon_settlement_status.md` — original residual figures

## Caveats

- Scope-locked to 2025-01-01+ per `project_accounting_scope_2025_start.md`. 2024 lines are intentionally excluded.
- The matching is fuzzy (partner + amount + date ± 2 days). Real reconciliation may need exact-amount tolerance ± $0.01 for FX rounding.
- Multi-currency (AMCA in CAD, Amamx in MXN) — match in the line's currency, not company currency, to avoid FX-noise false negatives.
