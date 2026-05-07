# Recipe — Chart of Accounts Gap Audit

## Question

Does our current chart of accounts match the recommended structure from Decision Memo §B / Research §2.5? Where are we missing buckets, where are we over-granular?

## Query — XML-RPC

```python
accounts = execute_kw('account.account', 'search_read', [[
    ('deprecated', '=', False),
]], {'fields': ['id', 'code', 'name', 'account_type', 'reconcile']})
```

## Interpretation — diff against recommended

The recommended structure (from Decision Memo §B):

**Revenue (4xxx):**
```
4100  Amazon US Product Revenue
4101  Amazon US Shipping Revenue
4110  Amazon US Refunds (contra-revenue)
4120  Amazon US Promotional Discounts (contra-revenue)
4130  Amazon US Gift Wrap Revenue
4200s Amazon CA same series
4300s Shopify same series
4400s Walmart same series
4500s TikTok same series
4600s Wholesale (aggregator) same series
```

**Sales tax (23xx):**
```
2300  Sales Tax Payable — MarketplaceFacilitator (clears to zero)
2310  Sales Tax Payable — Self-Collected
```

**COGS (51xx):**
```
5100  COGS — Finished Goods
5110  COGS — Inbound Freight (landed)
5120  Inventory Write-Off — Damaged / Expired
5130  Inventory Write-Off — FBA Lost (gross)
```

**Selling expenses (61xx, below gross margin):**
```
6100  Amazon Referral Fee
6105  Amazon FBA Per-Unit Fulfillment
6106  Amazon FBA Weight-Based Fee
6110  Amazon FBA Storage
6111  Amazon FBA Long-Term Storage
6112  Amazon FBA Removal / Disposal
6113  Amazon FBA Inbound Defect / Lost-Inbound
6115  Amazon Subscription (Pro Seller)
6120  Amazon Refund Administration Fee
6125  Amazon Regulatory Fees (battery / EPR)
6150  Amazon Advertising — Sponsored Products
6151  Amazon Advertising — Sponsored Brands
6152  Amazon Advertising — Sponsored Display / DSP
6155  Google Ads
6156  Meta Ads
6160  FBA Reimbursements (Other Income / contra to 5130)
6170  FBA Liquidations Recovery (Other Income)
6190  Amazon VC Chargebacks
```

**Other / financing:**
```
2400  Amazon Lending — Principal
7300  Amazon Lending Interest Expense
```

**Clearing (10xxx):**
```
101402  AMUS-In-Transit (Settlement-Period Accrual / Reserve)
101403  AMUS-Cleared (Deposit-in-Transit)
101502  AMCA-In-Transit
101503  AMCA-Cleared
... etc per channel that clears via settlement
```

## Output format

```
COA Gap Audit — prod — 2026-05-07
══════════════════════════════════
Total accounts: <N>
Matches recommended: <M>
Missing recommended buckets: <X>
Existing accounts not in recommended (could be over-granular or company-specific): <Y>

MISSING — recommend creating:
  6160  FBA Reimbursements (Other Income)
  6170  FBA Liquidations Recovery (Other Income)
  6190  Amazon VC Chargebacks
  2300  Sales Tax Payable — MarketplaceFacilitator
  ...

PRESENT but CONSOLIDATE candidates (over-granular):
  6101 Amazon FBA Pick & Pack Fee — could fold into 6105 if no separate reporting needed
  6102 Amazon FBA Order Handling Fee — same
  ...

PRESENT but RENAME candidates:
  4100  "Amazon Sales" → "Amazon US Product Revenue" (separate from shipping)
  ...

UNKNOWN purpose (manual review):
  9920  "Misc Adjustments"  — what flows here?
  ...

Recommended next:
  - For each MISSING bucket: ask Khristian whether to create now or defer.
  - For CONSOLIDATE candidates: only consolidate if zero postings in last 12 months.
  - For RENAME: rename only after confirming no external reports reference the old name.
```

## Action template

The auditor only reports the gap. Account creation / rename / archive lives in a separate setup script that Khristian must approve.

## Cross-references

- Decision Memo §B (all sections) — recommended COA structure
- Research §2.5 — Recommended fee bucket structure
- Anti-Pattern #11 — One sales journal for everything (companion to over-broad COA)

## Caveats

- The "recommended" structure is a default. Some companies legitimately don't need every bucket (e.g., no VC presence → no 6190 needed). Flag MISSING but don't insist.
- Account renames break external integrations and historical reports. Always check the Xero rules migration repo first (per memory `project_xero_bank_rules.md`) — renaming accounts that Xero rules reference will silently break new bank-rec.
- Sub-account / parent hierarchies aren't surfaced in this basic audit. If your COA uses parent accounts heavily, add a hierarchy view to the recipe.
