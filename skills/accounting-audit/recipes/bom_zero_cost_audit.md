# Recipe — BOM Zero-Cost Component Audit

## Question

Do any `mrp.bom` records have components with `standard_price == 0`? These silently undervalue finished-good SVL when subcon MOs run, distorting COGS.

This is Anti-Pattern #8 from the research — a known Odoo subcontracting pitfall.

## Query — XML-RPC

```python
# 1. All active subcontracting BOMs
boms = execute_kw('mrp.bom', 'search_read', [[
    ('type', '=', 'subcontract'),
    ('active', '=', True),
]], {'fields': ['id', 'product_tmpl_id', 'product_id', 'subcontractor_ids', 'bom_line_ids']})

# 2. For each BOM, fetch components and their standard_price
zero_cost_findings = []
for bom in boms:
    lines = execute_kw('mrp.bom.line', 'search_read', [[
        ('bom_id', '=', bom['id']),
    ]], {'fields': ['id', 'product_id', 'product_qty']})

    for line in lines:
        product = execute_kw('product.product', 'read',
            [line['product_id'][0]],
            {'fields': ['id', 'name', 'standard_price', 'categ_id', 'list_price']})[0]

        if product['standard_price'] == 0:
            zero_cost_findings.append({
                'bom_id': bom['id'],
                'fg_product': bom['product_tmpl_id'][1],
                'component': product['name'],
                'qty': line['product_qty'],
                'category': product['categ_id'][1],
                'subcontractor': bom['subcontractor_ids'][1] if bom['subcontractor_ids'] else 'NONE',
            })
```

## Interpretation

| Pattern | Meaning | Action |
|---|---|---|
| Component is a label / packaging with $0 standard | Possibly intentional (cost embedded in subcon fee for Type B BOM) | Verify against BOM type — if Type B label-only, OK; otherwise fix |
| Component is a raw material / API with $0 standard | Almost certainly a master-data error | Flag — get cost from latest PO line or vendor pricelist |
| Component is a sub-assembly (manufactured) with $0 standard | Multi-level BOM cost rollup never ran | Run `bom._compute_costs()` or set cost manually |

## Output format

```
BOM Zero-Cost Component Audit — prod — 2026-05-07
══════════════════════════════════════════════════
Active subcontracting BOMs: <N>
BOMs with at least one $0-cost component: <K>

By severity:
  HIGH (raw material / API at $0):     <a>  ← fix immediately
  MEDIUM (sub-assembly at $0):          <b>  ← cost-rollup didn't run
  LOW (label / packaging at $0):        <c>  ← verify intentional (Type B)

Top 15 HIGH findings:
  fg_product             component               qty    category         subcon
  ---------------------  ---------------------  -----  --------------  ------------
  WSS00001 Inositol      Magnesium Stearate      100   Raw Materials   IMN
  ...

Recommended next:
  - HIGH: pull latest PO unit price for each component, set as standard_price
  - MEDIUM: run cost rollup on the affected BOMs
  - LOW: cross-check against BOM type — if Type B, file as known-OK
```

## Action template

Fix script lives outside the auditor (in `projects/odoo/scripts/fix_bom_zero_cost.py`). The auditor only reports.

```python
# Sketch — NOT in this skill
# For HIGH findings:
# 1. Find latest PO line for the component
# 2. Use the PO unit price as standard_price
# 3. Update via product.product.write({'standard_price': X})
# 4. Recompute affected BOMs' total cost
```

## Cross-references

- Decision Memo §B9 — Three BOM templates (Type A/B/C)
- Decision Memo §B10 — FIFO costing
- Research §3.5 — Common pitfalls #2 (Component cost = $0)
- Anti-Pattern #8

## Caveats

- Some Type B BOMs intentionally have $0 cost on the label (subcon's materials embedded in unit fee). The auditor should flag these as LOW, not HIGH, by checking BOM type / component category.
- For multi-level BOMs (sub-assembly is itself a manufactured product), the cost rollup is fragile per Research §3.5 #5. Avoid depending on it; set standard_price directly when possible.
- Inactive BOMs are excluded — but archived BOMs may still be referenced by historical MOs. Out of scope for this audit (would need a separate "historical BOM cost integrity" recipe).
