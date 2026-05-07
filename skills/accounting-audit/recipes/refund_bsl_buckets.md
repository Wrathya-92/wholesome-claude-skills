# Recipe — Refund BSL Bucket Audit

## Question

How many unreconciled refund bsls do we have, split by classification?
- so_invoiced (refund matched to a posted invoice)
- so_to_invoice (refund matched to an SO that's never been invoiced)
- no_so + reimbursement-coded (Amazon paid us back for lost/damaged inventory)
- no_so + non-coded (true orphan — investigate)

Baseline from `project_wss_amazon_settlement_status.md` (2026-05-01): 842 unreconciled refund bsls = 280 so_invoiced + 17 so_to_invoice + 545 no_so. Target after Phase 1-4 implementation: <50.

## Query — XML-RPC

```python
# 1. All unreconciled refund bsls scoped to 2025+
refunds = execute_kw('account.bank.statement.line', 'search_read', [[
    ('is_refund_line', '=', True),
    ('is_reconciled', '=', False),
    ('date', '>=', '2025-01-01'),
]], {'fields': [
    'id', 'date', 'amount', 'payment_ref', 'journal_id',
    'refund_invoice_id', 'amazon_order_reference',  # confirm field name
    'settlement_report_id',
]})

# 2. For each, classify:
#    a. has refund_invoice_id → so_invoiced (already linked)
#    b. parse Amazon order ref from payment_ref — if found, look up SO:
#       - SO exists, has posted invoice → so_invoiced (just not linked yet)
#       - SO exists, no posted invoice → so_to_invoice
#       - no SO → check if event_type field has reimbursement code
#         - reimbursement-coded → no_so + reimbursement
#         - else → no_so + non-coded (true orphan)
```

Reimbursement event-type codes (from research §2.1):
```
WAREHOUSE_LOST, WAREHOUSE_DAMAGE, INBOUND_CARRIER_DAMAGE,
FREE_REPLACEMENT_REFUND_ITEMS, MISSING_FROM_INBOUND,
REVERSAL_REIMBURSEMENT, FBA Inventory Reimbursement
```

## Output format

```
Refund BSL Bucket Audit — prod — 2026-05-07
════════════════════════════════════════════
Total unreconciled refund bsls: 842

By classification:
  so_invoiced               280  ($X.XX)  — Phase 1 invoiced-refund button (v17.0.4.0.0 stub)
  so_to_invoice              17  ($X.XX)  — Phase 3 manual review per Decision Memo §A3
  no_so + reimbursement     ~XX  ($X.XX)  — Phase 4 → 6160 FBA Reimbursements
  no_so + non-coded         ~XX  ($X.XX)  — Phase 4 → suspense, ops review

By journal:
  AMUS    XXX
  AMCA     XX
  Amamx     X

By age:
  < 30 days     XX
  30-90 days   XXX
  90-180 days  XXX
  > 180 days   XXX  ← legacy backlog

Top 10 oldest no_so non-coded (investigate first):
  bsl_id  date         amount         journal  payment_ref
  ...

Recommended next:
  - so_invoiced: ship Phase 1 (fill _reconcile_ar_side stub) — depends on Decision Memo §A1
  - so_to_invoice: queue 17 for manual review with Khristian
  - no_so + reimbursement: classifier script (~3hr work)
  - no_so + non-coded: ops investigation
```

## Action template

The auditor produces classification counts. The fixes live elsewhere:
- so_invoiced fix: `projects/Odoo-Stage2026/custom_addons/wss_amazon/` — finish v17.0.4.0.0 stubs
- so_to_invoice fix: manual ticket per bsl
- no_so + reimbursement fix: `projects/odoo/scripts/classify_no_so_refunds.py` (write when needed)

## Cross-references

- Decision Memo §A1 — AR-reconciliation pattern (blocks so_invoiced fix)
- Decision Memo §A3 — 17 so_to_invoice handling
- Decision Memo §B4 — refund-no-SO classification (two buckets)
- Research §2.6 — Refund treatment
- Memory `project_wss_amazon_settlement_status.md` — original 842/280/17/545 split

## Caveats

- Field name `amazon_order_reference` vs `amz_order_reference` — confirm in DB before relying on it (TODO in `wss_amazon/TODO_v17.0.4.0.0.md`).
- Some refund bsls may be partial-amount refunds against partial-amount invoices — bucket them by SO match, not by amount.
- Multi-currency: counts should split by journal so AMCA/Amamx don't get summed in USD.
