---
name: po-workflow
description: Draft a Wholesome Story Purchase Order in Odoo from a vendor receipt/invoice or natural-language request, with strict anti-duplicate vendor handling. Use when the user (usually Taka) says "place a PO", "create a purchase order", "I need to order X from Y", "book the PO for invoice N", or attaches a vendor receipt/invoice PDF and asks to record the order. Covers IMN, Nutraself, Fifth Nutra, Custom Co-Pak, Yamanaka, Revolution. Today the skill outputs a payload for manual Odoo entry; switches to live creation once MCP write tools land.
---

# po-workflow

Help WSS users (primarily **Taka**) create Purchase Orders in Odoo cleanly, with strong safeguards against the historical problem of duplicate vendor records.

## When this skill fires

Trigger phrases (any of):
- "Place a PO" / "create a purchase order" / "place this order"
- "I need to order [X] from [Y]"
- User attaches a vendor invoice / receipt / PO PDF and asks to record it
- "Book the PO for invoice [N]"

## The non-negotiable rule

**Never auto-create a vendor partner without explicit user confirmation. Never silently re-create a PO that may already exist.**

Confirmed past incidents: duplicate Yamanaka vendor (867 canonical vs 874199 duplicate), and duplicate IMN PO P00144 (2026-03-18, $12,875, never linked to its Monday board entry). Both came from the same rushed-entry reflex. See `reference/vendor-anti-duplicate.md` for the full playbook and Monday cross-ref check.

## Workflow

### Step 1 — Understand the request

If the user attached a receipt/invoice image or PDF:
- Use vision to extract: vendor name, vendor address (if shown), invoice number, invoice date, line items (description, qty, unit price), order/PO ref if visible, totals.
- Confirm with the user: "I see this is from **[vendor]** for **[N items totaling $X]** on **[date]**. Correct?"

If the user typed a natural-language request:
- Confirm: "You want to order **[qty] [product]** from **[vendor]**, correct?"
- If missing fields (no qty, no price, no expected delivery date), ask for them one at a time.

### Step 2 — Resolve the vendor (anti-duplicate gate)

Use the Odoo MCP `find_partner` tool with the vendor name from the receipt/request.

**Decision tree:**

```
Single high-confidence match (exact name OR name + address match):
  → Show: "Found existing vendor: [name] (id=N, address, phone). Use this one? (yes/no)"
  → Require explicit "yes" before proceeding.
  → On "no": go to "no match" branch.

Multiple plausible matches (fuzzy hits):
  → List top 5 with id, name, address, supplier_rank.
  → Ask: "Which one is the right vendor? (pick a number, or say 'none of these')"
  → On "none of these": go to "no match" branch.

No match found:
  → Show the receipt header data we have: name, address, phone, tax ID if available.
  → Say: "No existing vendor matches. Want me to create a NEW partner record with:
       Name: [exact name from receipt]
       Address: [address]
       ...
     (yes/no)?"
  → Require explicit "yes" before creating.
  → If user says "yes": create via `res.partner` write with supplier_rank=1.
  → If user says "no": stop. The PO cannot proceed.
```

**Critical phrasing rules:**
- Never say "Press Enter to confirm" — always require typed "yes" or a numeric pick.
- If the user replies with just the vendor name (e.g. "Intermountain Nutrition"), interpret as ambiguous — re-show candidates rather than assuming.
- If the user says "create new" without saying which name, ask for the exact spelling — never guess.

### Step 3 — Resolve products (per line item)

**Hardcoded gates — check BEFORE any product lookup:**

- **Discontinued teas (WSS00020, WSS00021, WSS00022).** If any line item matches one of these SKUs by code or by name ("Happy Milk Lactation Tea", "Delicious Spiced Dandelion Tea", "Tummy Time Digestion Support Tea"), STOP and refuse: "This product is discontinued — confirm with Sebastian before any new PO is created against it." Do not proceed until Sebastian explicitly confirms.
- **Inactive / archived products.** If a search hit returns with `active=False`, do not silently use it — surface the archived state and ask the user to confirm intent.

For each receipt line that passes the gates:

- Search `product.template` by name (and SKU if shown on receipt) using `odoo_search_read`.
- Show top matches with id, default_code (SKU), and current standard_price.
- Ask the user to confirm or pick.
- If no match: ask whether to create a new product OR if this is a non-inventory line (e.g. pallet charge, freight).

For pallet charges / freight / testing services: WSS has standard non-inventory products in Odoo for these. Search for "Pallet Charges", "Freight Shipping", "Testing Services" — most receipts include these as line items.

### Step 4 — Compose and confirm the draft PO

Build a draft `purchase.order` payload:
- partner_id: from Step 2
- date_order: today
- order_line: one row per line item, with product_id, product_qty, price_unit, optional name override
- currency_id: from receipt or vendor default
- partner_ref: invoice/receipt number from the document

Show the user a clean summary table:
```
Vendor: Custom Co-Pak (id 866)
Order date: 2026-05-15
Vendor ref: 97614

Lines:
  Mama-To-Be Fertility Tea  ×  5,000  @  $4.11  =  $20,550.00
  Pallet Charges            ×      8  @ $25.00  =     $200.00
                                                  -------------
                                          TOTAL:    $20,750.00

Looks right? Type YES to proceed.
```

What "proceed" means depends on the execution mode (see "Execution modes" below):

- **Live mode:** call `purchase.order` create via MCP, return the PO name (e.g. P00126) + Odoo URL.
- **Draft-payload mode (today):** output the JSON payload + the 4-step Odoo UI checklist, then wait for Taka to come back with the PO number Odoo assigned.
- **Preview mode:** stop here; do not create or output the payload. Wait for "go" or revisions.

### Step 5 — Confirm the PO + queue the bill hand-off

**Live mode (when MCP writes are enabled):**

- Show: "PO P00126 created in draft. Confirm it now (sets state=purchase, creates expected receipt)? Type YES."
- On YES: call `button_confirm` on the PO via MCP write.
- Then post a chatter note on the PO via `add_chatter_note`:
  > "PO created via po-workflow skill on {date} from {receipt ref/source}. Vendor invoice expected per {vendor} cadence. Khristian: please create vendor bill linked here via `invoice_origin` once invoice arrives."
- This chatter note IS the hand-off — Khristian already follows the IMN/Fifth Nutra/etc. POs and gets pinged.

**Draft-payload mode (current state, since MCP write tools for purchase.order and res.partner are not yet exposed):**

- Output the PO payload as a clean JSON block + a numbered manual-entry checklist for Odoo Purchases → Purchase Orders → Create.
- After Taka pastes/clicks through Odoo and confirms the PO, ask: "What's the PO number Odoo gave it (P00XXX)?"
- Once provided, post the same hand-off chatter note via `add_chatter_note` on the new PO (chatter writes ARE available — see "Tools used" section).

**Either mode — post-creation expectations** (see "After the PO is created" section below). Don't accidentally signal to Taka that the bill should appear immediately — most of these vendors don't work that way.

## After the PO is created — what to expect (vendor-specific cadence)

Different vendors have different invoice cadences. Setting Taka's expectations up-front prevents him from chasing bills that aren't due yet:

- **Intermountain Nutrition (IMN)** — invoices ONLY after they ship finished units. An IMN PO that sits open for weeks/months with `state=purchase` / `invoice_status=to invoice` and zero bills is the normal in-flight state, not a missing-bill problem. The Odoo `stock.picking` may also auto-close at PO confirmation (timestamps `date_done == date_order` to the second — paperwork formality, not physical receipt). Monday board 1585501332 reflects true production status via the `color_mkrvtzep` ("Odoo Receive/Bill") column.
- **Custom Co-Pak** — similar pattern to IMN for finished teas (subcontract assembler, pay-on-ship).
- **Fifth Nutra / Revolution / Yamanaka** — invoice typically arrives with or shortly after the shipment. If no invoice within ~2 weeks of expected delivery, follow up with the vendor directly.
- **Nutraself** — bills directly for finished goods; expect one invoice per shipment, usually within a few days.

If the user later asks "where is the bill for P00XXX?", check Monday + the receipt state first before assuming Khristian missed it.

## Phases — what this skill does today vs later

**Phase 1 (partial today — full once MCP writes land):**
- Receipt-to-PO parsing — DONE
- Strict vendor anti-duplicate gate — DONE
- Product resolution (with hardcoded discontinued-tea gate) — DONE
- Draft PO creation — currently outputs JSON payload + Odoo UI checklist (draft-payload mode); flips to live MCP create once write tools land
- Optional immediate confirmation — live mode only
- Hand off to Khristian via chatter note on the PO — DONE (works today via `add_chatter_note`)

**Phase 2 (next):**
- Once vendor sends invoice, auto-create matching Vendor Bill in draft against the PO
- Surface for Khristian to review/post
- Solves the dangling-bill pattern (Custom Co-Pak P00092, Revolution P00010-12, etc.)

**Phase 3 (after BOM cleanup):**
- For finished-goods POs (with IMN, Nutraself, Custom Co-Pak):
  - Look up BOM for each FG line
  - For each BOM component, check stock + open upstream POs
  - If insufficient: BLOCK the PO and prompt for upstream PO details
- Soft fallback when BOM missing: warn but allow (do not block)

**Phase 4 (later):**
- Cascade PO creation: when FG PO needs upstream POs, create them as a linked chain
- Suggest standard quantities/prices from past POs

## Tools used + current capability

**Reads (available today, always):**
- Odoo MCP — `find_partner`, `odoo_search_read`, `odoo_read`, `odoo_search_count`, `get_purchase_order`, `get_invoice`, `recent_orders`.
- Monday MCP — for cross-referencing POs against vendor production boards (IMN board 1585501332, Fifth Nutra 2783690358, Revolution 2899286739).

**Writes available today (limited):**
- Odoo MCP `add_chatter_note` only — enough for the post-creation hand-off chatter note, but NOT enough for live PO/vendor creation.

**Writes NOT yet exposed in the MCP (this is the Phase 1 blocker):**
- `purchase.order` create — would enable drafting POs from this skill directly.
- `purchase.order.button_confirm` — would let the skill flip the PO from draft to purchase state.
- `res.partner` create — would let the skill create a new vendor record after the anti-duplicate gate clears.

Sebastian is working on adding these to `wholesome-odoo-mcp` `tools/writes.py`. Until they land, run in **draft-payload mode** (below).

## Execution modes

**Draft-payload mode (current default):**
1. Walk Steps 1-3 normally (parse receipt → vendor anti-dup gate → product resolution).
2. In Step 4, instead of creating the PO, output:
   - A clean human-readable summary table.
   - A JSON payload block (the exact `purchase.order.create` args).
   - A 4-step Odoo UI checklist: "Open Purchases → New → paste vendor, ref, date → add lines → Save Draft → Confirm".
3. Tell Taka up-front at the start of the conversation: "Running in draft-payload mode — I'll prepare the PO data, you'll click through Odoo to actually create it. Once Sebastian enables MCP write tools I'll switch to creating it directly."
4. After Taka confirms in Odoo, capture the PO number and post the hand-off chatter note via `add_chatter_note`.

**Live mode (once MCP write tools land):**
1. Same Steps 1-3.
2. Step 4 calls `purchase.order.create` directly via MCP.
3. Step 5 calls `button_confirm` + posts the hand-off chatter.
4. Detect mode at session start: try a feature-flag check (e.g. ToolSearch for the write tools by name) — if found, use live; if not, draft-payload.

**Preview mode (always available, opt-in):**

If the user says "preview", "dry-run", "show me what you'd do", or "don't create it yet" at any point, walk Steps 1-4 but STOP at the draft summary in Step 4. Do not output the JSON payload (draft mode) and do not create the PO (live mode). Then ask: "Looks right? Say 'go' to actually create / output the payload, or tell me what to change."

Recommend preview mode for Taka's first 3-5 receipts so he sees how the skill thinks before any real PO is created.

## When NOT to use this skill

- **PO lookup / status questions** ("what's the state of P00136?", "show me all open Custom Co-Pak POs", "did P00144 get billed?") — those are read-only and don't need this skill. Use Odoo MCP `get_purchase_order` or `odoo_search_read` directly. This skill is for CREATING POs, not querying them.
- Sales orders (different model, different workflow).
- Vendor bill creation alone (Phase 2 territory — not yet built).
- Receipt of goods (`stock.picking` confirm) — that's the warehouse team's flow.
- Anything Custom Co-Pak / Yamanaka / Revolution-related that's older than 2025 — those are historical and need accounting cleanup first (see `reference_tea_supply_chain` in user memory).

## Read these references when relevant

- `reference/vendor-component-map.md` — canonical map of which vendor supplies what to which finished good. Read when the user asks about a specific FG product to confirm supplier identities.
- `reference/receipt-parsing-guide.md` — vision parsing tips for the typical receipt formats we see (IMN, Custom Co-Pak, Fifth Nutra, Revolution). Read when receipt fields don't parse cleanly.
- `reference/vendor-anti-duplicate.md` — extended duplicate detection logic and known-aliases table (e.g. "Custom Copac" → "Custom Co-Pak"; "Yamanaka" might match 867 or 874199 — 867 is canonical).

## What to do if you can't proceed

Stop and surface clearly:
- If user is ambiguous → ask one clarifying question
- If MCP write tool is unavailable → tell user to ask Sebastian to enable it; offer to draft the PO payload as text for manual entry
- If vendor lookup hits an apparent duplicate → flag it and ask Sebastian to merge

Never silently invent or guess.
