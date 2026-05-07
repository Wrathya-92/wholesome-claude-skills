# Recipe — Per-Channel Margin Comparison

## Question

For the most recent full month, what is the gross margin (revenue − COGS) by channel, and what is the ad burden + fee burden as % of revenue per channel? Are any channels systematically under-margined?

This is the per-channel P&L from Decision Memo §C1 — produced as a draft until the dashboard is built.

## Query — SQL (heavy aggregation; XML-RPC is impractical)

```sql
WITH month_lines AS (
  SELECT
    aml.date,
    aml.debit,
    aml.credit,
    aa.code AS acct_code,
    aaa.name AS analytic_channel,
    aml.move_id
  FROM account_move_line aml
  JOIN account_account aa ON aa.id = aml.account_id
  LEFT JOIN account_analytic_distribution_line adl ON adl.move_line_id = aml.id
  LEFT JOIN account_analytic_account aaa ON aaa.id = adl.account_id
  WHERE aml.parent_state = 'posted'
    AND aml.date >= date_trunc('month', CURRENT_DATE - INTERVAL '1 month')
    AND aml.date <  date_trunc('month', CURRENT_DATE)
)
SELECT
  COALESCE(analytic_channel, 'UNTAGGED') AS channel,

  -- Revenue (4100-series, contra-revenue subtracted)
  SUM(CASE WHEN acct_code LIKE '41%' AND acct_code NOT LIKE '411%' AND acct_code NOT LIKE '412%' THEN credit - debit ELSE 0 END) AS gross_revenue,
  SUM(CASE WHEN acct_code LIKE '411%' OR acct_code LIKE '412%' THEN credit - debit ELSE 0 END) AS contra_revenue,

  -- COGS
  SUM(CASE WHEN acct_code LIKE '51%' THEN debit - credit ELSE 0 END) AS cogs,

  -- Selling expenses
  SUM(CASE WHEN acct_code BETWEEN '6100' AND '6149' THEN debit - credit ELSE 0 END) AS amazon_fees,
  SUM(CASE WHEN acct_code BETWEEN '6150' AND '6159' THEN debit - credit ELSE 0 END) AS ad_spend,

  -- Other income (offsets)
  SUM(CASE WHEN acct_code BETWEEN '6160' AND '6179' THEN credit - debit ELSE 0 END) AS other_income

FROM month_lines
GROUP BY channel
ORDER BY gross_revenue DESC;
```

## Interpretation

Gross margin = `(gross_revenue + contra_revenue) - cogs` (contra is negative).
Contribution margin = `gross_margin - amazon_fees - ad_spend + other_income`.

| Pattern | Verdict |
|---|---|
| Channel with gross margin < 30% | **Investigate** — supplements typically 50-70% retail, 35-50% wholesale |
| Channel with ad burden > 20% of revenue | **Marketing efficiency review** — typical Amazon CPG ceiling |
| Channel with fee burden > 25% of revenue | **Pricing review** — Amazon fees alone often hit 15-20%, more = repricing needed |
| `UNTAGGED` revenue > 5% of total | **Master data hygiene** — postings missing channel analytic tag |

## Output format

```
Per-Channel Margin Comparison — prod — April 2026 (or latest full month)
═════════════════════════════════════════════════════════════════════════
Channel         Revenue     COGS    GM%    Ad%    Fee%   Contrib%
──────────────  ─────────  ──────  ─────  ─────  ──────  ────────
Amazon US        $X.XM     $X.XK    XX%    XX%    XX%      XX%
Amazon CA        $X.XK     $X.XK    XX%    XX%    XX%      XX%
Shopify          $X.XK     $X.XK    XX%     X%     X%      XX%
Walmart          $X.XK     $X.XK    XX%     X%     X%      XX%
TikTok            $X.XK    $X.XK    XX%    XX%    XX%      XX%
Wholesale-Agg    $X.XK     $X.XK    XX%     X%     X%      XX%
UNTAGGED          $X.XK     $X.XK   ─      ─      ─        ─

Flags:
  ⚠ Amazon US ad burden 24% (above target 20%)
  ⚠ TikTok GM 28% (below 30% threshold)
  ⚠ UNTAGGED revenue $5.4K (3% of total) — analytic-tag drift on YYYY-MM-DD postings

Recommended next:
  - Investigate TikTok COGS — compare standard cost vs actual
  - Tune Amazon US ad bids on top-spend campaigns
  - Backfill UNTAGGED tag on the YYYY-MM-DD JEs
```

## Action template

This recipe is reporting-only. Actions:
- Investigate flagged channels by drilling specific accounts and analytic tags
- Surface the report to Shinghi monthly (board prep)
- Build a dashboard version once Decision Memo §C1 is approved

## Cross-references

- Decision Memo §B6 — Per-channel sales journals + analytic plan
- Decision Memo §B8 — Ad spend below gross margin
- Decision Memo §C1 — Per-channel P&L as first-class report (Shinghi priority call)
- Research §4.6 — Recommended pattern (multi-channel)

## Caveats

- Requires the analytic plan + per-channel tags to be configured. If not, all revenue lands as UNTAGGED.
- Refunds posted to 4110-series are netted from gross_revenue here — that's correct per GAAP, but if Khristian wants to see refund volume separately, split into a refund-rate column.
- Wholesale aggregator margin is structurally lower than DTC — don't compare directly. Flag relative to wholesale benchmarks, not retail.
- COGS allocation by channel relies on per-SO COGS posting (Anglo-Saxon). If Continental accounting is in use, COGS is at period-end and can't be split per channel — different recipe needed.
