# Recipe — Ad Spend in COGS Audit

## Question

Are any advertising postings (Amazon Sponsored Products / Brands / DSP, Google Ads, Meta Ads) hitting a 51xx (COGS) account instead of the correct 6150-6156 below-gross-margin selling-expense buckets?

This is Anti-Pattern #1 from the research — the single biggest CPG accounting mistake. Distorts cross-channel margin comparability.

## Query — SQL (preferred for this one — XML-RPC is slow on aggregations)

```sql
-- All postings to 51xx COGS accounts in 2025+ that look ad-related
SELECT
    aml.date,
    aml.name AS line_label,
    aml.debit,
    aml.credit,
    aa.code AS account_code,
    aa.name AS account_name,
    aj.code AS journal_code,
    rp.name AS partner_name,
    am.ref AS move_ref,
    am.id AS move_id
FROM account_move_line aml
JOIN account_account aa ON aa.id = aml.account_id
JOIN account_journal aj ON aj.id = aml.journal_id
JOIN account_move am ON am.id = aml.move_id
LEFT JOIN res_partner rp ON rp.id = aml.partner_id
WHERE aa.code LIKE '51%'
  AND aml.date >= '2025-01-01'
  AND (
    LOWER(aml.name) ~ 'sponsored|ad spend|advertising|amazon ads|google ads|meta ads|facebook ads|sponsored products|sponsored brands|dsp'
    OR LOWER(rp.name) ~ 'amazon advertising|google|meta|facebook'
    OR LOWER(am.ref) ~ 'sponsored|advertising|ad spend'
  )
ORDER BY aml.date DESC, aml.debit DESC;
```

## Query — XML-RPC fallback

```python
# Domain isn't expressive enough for the regex — fetch broader and filter in Python
candidates = execute_kw('account.move.line', 'search_read', [[
    ('account_id.code', 'like', '51%'),
    ('date', '>=', '2025-01-01'),
]], {'fields': ['id', 'date', 'name', 'debit', 'credit', 'account_id', 'journal_id', 'partner_id', 'move_id', 'ref']})

ad_keywords = ['sponsored', 'advertising', 'amazon ads', 'google ads', 'meta ads',
               'facebook ads', 'dsp', 'ad spend']

findings = [c for c in candidates if any(kw in (c['name'] or '').lower()
                                          or kw in (c['ref'] or '').lower()
                                          for kw in ad_keywords)]
```

## Interpretation

| Pattern | Verdict |
|---|---|
| Posting to 51xx with "Sponsored Products" in label, partner = Amazon Services | **Misclassified** — should be 6150 |
| Posting to 51xx with "Google Ads" partner | **Misclassified** — should be 6155 |
| Posting to 51xx with "ad spend" reference but partner is a freight forwarder | False positive (likely "freight ad valorem") — exclude |
| Posting to 51xx for "Amazon Vine" | **Correctly contra-revenue?** Vine is GAAP-presumed contra-revenue — should be 4120s |

## Output format

```
Ad Spend in COGS Audit — prod — 2026-05-07
═══════════════════════════════════════════
Postings to 51xx with ad-related labels: <N> lines, $<X> total
Date range: 2025-01-01 → 2026-05-07

By account:
  5100 — COGS — Finished Goods       <a>  $<x>
  5110 — COGS — Inbound Freight      <b>  $<x>  ← false positive risk (freight)
  5120 — Inventory Write-Off         <c>  $<x>

By suspected category:
  Amazon Sponsored Products  <a>  $<x>  → should be 6150
  Amazon Sponsored Brands    <b>  $<x>  → should be 6151
  Amazon DSP                 <c>  $<x>  → should be 6152
  Google Ads                 <d>  $<x>  → should be 6155
  Meta Ads                   <e>  $<x>  → should be 6156
  Amazon Vine                <f>  $<x>  → should be 4120s (contra-revenue)

Total reclassification needed: $<TOTAL>
P&L impact: COGS down $<TOTAL>, Selling Expense up $<TOTAL_SE>, Contra-Revenue up $<TOTAL_CR>
                       Gross Margin INCREASES by $<TOTAL>

Top 10 lines (largest):
  date         account  amount      partner              label
  ...

Recommended next: reclassification JE per month grouping. Surface to Khristian for sign-off
                  (changes prior-period gross margin).
```

## Action template

Reclassification is a Khristian decision (changes prior-period margin). The auditor only reports.

```python
# Fix path — manual, NOT in this skill
# Per affected month:
# 1. Aggregate misclassified amounts by source account + target account
# 2. Draft a reclass JE: DR target (6150-6156), CR source (5xxx)
# 3. Khristian approves + posts
# 4. Going forward: fix the connector / vendor bill mapping that caused the misposting
```

## Cross-references

- Decision Memo §B8 — Ad spend always below gross margin
- Research §4.5 — Ad spend categorization
- Anti-Pattern #1 (top of research's anti-pattern list)

## Caveats

- "Amazon Advertising" partner postings to 5110 might be **inbound freight ads** (rare but exists). Cross-check the partner's contact subtype.
- Vine fee is genuinely ambiguous — some CPG accountants classify as advertising, some as contra-revenue. Default GAAP presumption is contra-revenue. Flag separately.
- This audit is most useful run quarterly, not weekly — reclass JEs are heavy lift, batch them.
