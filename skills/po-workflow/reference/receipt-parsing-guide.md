# Receipt parsing guide

Vendor-specific patterns for parsing PDF/image receipts into structured PO data.

## General fields to extract (every receipt)

- **Vendor name** — header, often top-left, may be in a logo
- **Vendor address** — header block
- **Vendor phone / email / tax ID** — header block (sometimes footer)
- **Invoice number** — usually "Invoice #", "INV", "IN######", or similar
- **Invoice/PO date** — distinct from due date
- **Line items table** — Description / Qty / Unit Price / Subtotal
- **Subtotal / tax / shipping / total** — bottom of document
- **Payment terms** — net 30, due on receipt, etc. (informational, not required for PO)

## Vendor-specific patterns

### Intermountain Nutrition

- Invoice numbers start with **IN** followed by 5-6 digits, e.g. `IN012747`
- Address: 1851 W. Utah Avenue, Payson, UT 84651
- Phone: 801-735-3864
- Line items typically include: finished product description + qty + unit price + per-unit shipping breakout
- Pallet charges often a separate line at $25/pallet
- "Testing Services" sometimes appears as a $250 line

### Custom Co-Pak

- Vendor address: 3737 Frankford Avenue, Philadelphia, PA 19124
- Phone: 215-743-2617
- Website: customcopak.com
- Invoice numbers visible as "Invoice# [5 digits]", e.g. `97614`
- Line items: finished tea product, sometimes with pallet/freight breakout

### Fifth Nutrisupply

- Invoice numbers are **5-digit bare numbers** (no prefix), e.g. `46824`
- Vendor address: 4951 Holt Blvd., Montclair, CA 91763
- Phone: 626-538-4368 or 626-321-0244
- Email: heather@fifthnutrisupply.net or info@fifthnutrisupply.net
- Line items mix raw ingredients with shipping
- **Important:** the shipping line on a Fifth Nutra invoice gets classified as Landed Cost (not part of raw ingredient cost). The skill should flag this when creating the PO so the bill creation step (Phase 2) splits the lines correctly.

### Revolution Print & Packaging

- Invoice number format: "RPP - [5 digits]" or just 5 digits, e.g. `20712`, `20720`
- Line items: label rolls priced "per M" (per 1,000 labels)
- Quantities often expressed as decimals (e.g. 6.6 = 6,600 labels)

### Yamanaka ind Co LTD

- Japan-based, invoices typically in JPY (Odoo company currency is USD)
- **Default currency conversion path:** pull the JPY→USD rate from Odoo's `res.currency.rate` for the invoice date:
  ```
  odoo_search_read(
    model='res.currency.rate',
    domain=[['currency_id.name','=','JPY'],['name','<=','<invoice_date>']],
    fields=['name','rate','inverse_company_rate'],
    order='name desc', limit=1)
  ```
  Show the rate found ("Using JPY rate from {date}: {rate}") and proceed. Only stop to ask the user if no rate exists for that date OR the most-recent rate is >7 days stale relative to the invoice date.
- Item names typically include "Soilon", "Tea Bag", "String", "Tag"
- May be bundled or split across multiple line items
- Yamanaka now has exactly **one** partner record: **id 874199** (the two were merged 2026-07-23; id 867 no longer exists) — see `vendor-anti-duplicate.md`.

### Nutraself

- US-based
- Invoice numbers: "NS-SI00XXXX" format
- Line items: finished goods (the products WSS resells)

## Edge cases

- **Multi-page receipts** — Custom Co-Pak and IMN sometimes split across 2-3 pages. Make sure to extract line items from ALL pages.
- **Handwritten amounts** — if you see handwritten corrections on a printed receipt, flag this to the user before proceeding.
- **Foreign currency** — Yamanaka invoices may show JPY. Ask the user for the conversion rate to use, or default to the Odoo company currency rate for the invoice date.
- **Pre-paid down payments** — some IMN invoices show "DP received, balance due". Treat as partial payment scenario, flag to user.
- **Combined invoices** — if one PDF contains multiple invoice numbers, parse each separately. Confirm with user how to handle (one PO per invoice, or one PO with multiple ref numbers).

## When the receipt is unclear

Stop and ask the user. Common asks:
- "I see two possible invoice numbers (12747 and 12745). Which is the right one for this PO?"
- "The line item description is cut off — does this say 'Myo-Inositol Powder 2.17oz' or 'Myo-Inositol Powder 2.33oz'?"
- "The total doesn't match the line items — should I trust the total or recompute from lines?"

Never invent missing data.
