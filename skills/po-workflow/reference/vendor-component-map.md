# Vendor ↔ Finished Good supply map

Canonical mapping of which vendor supplies what to which Wholesome Story finished good.

Captured 2026-05-15. Update as new products / vendors are added.

## Finished goods → vendors

### Inositol-based supplements (capsules + powders)

**Products:** WSS00001, WSS00002, WSS00003, WSS00004, WSS00009, WSS00017, WSS00018, WSS00025, WSS00031, WSS00032

| Component | Supplier | Notes |
|---|---|---|
| Manufacturing labor + their consumables (bottles, lids, scoops, capsule shells) | **Intermountain Nutrition** (id 863) | Subcontract assembler. Their invoice is labor + their materials only. |
| Inositol raw material + shipping of raws | **Fifth Nutrisupply** (id 869) | Shipping line on Fifth Nutra invoice goes to **Landed Cost**, not raw material cost. See `reference_fifth_nutra_shipping_lc` in user memory. |
| Other raw ingredients (MTHF, Vitamin D3, B6, Zinc, Magnesium, Folate, etc.) | **Fifth Nutrisupply** (id 869) | Same as above |
| Labels (printed rolls) | **Revolution Print & Packaging** (id 868) | Cost prorated per unit. Stored as label SKUs in Packaging Materials category. |

### Non-Inositol supplements (single-ingredient capsules)

**Products:** WSS00005 (Vitex), WSS00006 (Saw Palmetto), WSS00007 (NAC), WSS00008 (IP6), WSS00010 (Zinc+Mg+B6), WSS00011 (Berberine), WSS00012 (Spearmint), WSS00013 (DIM), WSS00023 (Ashwagandha), WSS00024 (Probiotics), WSS00026 (Male Fertility), WSS00027 (CoQ10)

Same pattern as Inositol — IMN for assembly + their consumables, Fifth Nutra for raw ingredients, Revolution for labels.

### Tea products

**Only WSS00019 survived launch.** WSS00020, WSS00021, WSS00022 are all **discontinued** — the missing BOMs on those three are intentional. They remain `active=True` in Odoo only to keep pending-returns transactions open. Should be archived once returns wind down.

| Product | Status |
|---|---|
| WSS00019 Mama-To-Be Fertility Tea | **ACTIVE** — has BOM (id 24, subcontract type, Custom Co-Pak) |
| WSS00020 Happy Milk Lactation Tea | Discontinued, kept open for returns |
| WSS00021 Delicious Spiced Dandelion Tea | Discontinued, kept open for returns |
| WSS00022 Tummy Time Digestion Support Tea | Discontinued, kept open for returns |

**Skill behavior:** if Taka attempts to place a PO for WSS00020/21/22, refuse with "This product is discontinued. Confirm with Sebastian before creating any new POs against it."

| Component | Supplier | Notes |
|---|---|---|
| Tea blend ingredients + assembly labor + their consumables | **Custom Co-Pak** (id 866) | Subcontract assembler — IMN-style model. Tea blend ingredients are their cost, included in their invoice. |
| Soilon biodegradable tea bags + strings + tags | **Yamanaka** (id 874199 — merged survivor; id 867 no longer exists) | Japan-based. Bundled as one SKU "Soilon Tea Bag, String and Tag" in Odoo. |
| Tea envelopes | (TBD — unknown supplier as of 2026-05-15) | Listed in BOM but supplier not identified |
| Outer boxes | (TBD) | Listed in BOM, supplier not identified |
| Labels | **Revolution Print & Packaging** (id 868) | Same as supplements |

### NutraSelf-manufactured products

**Vendor:** Nutraself (id 574179)

Different model — NutraSelf bills directly for finished goods. WSS supplies less than with IMN. Resolved 2026-05-15 via 3-way intercompany netting with Growve (see `reference_nutraself_open_debt` in user memory).

## Component vendors that are not directly tied to one FG

- **Yamanaka** — also supplies non-tea components (audit pending; only known use is tea Soilon parts)
- **Revolution Print & Packaging** — labels for all WSS products

## What this map is used for

When the user (Taka) places a PO for a finished good, the skill consults this map plus the product's BOM in Odoo to determine which upstream components/vendors are involved. In Phase 3 (component gate), the skill will use this to check stock + open POs across all relevant suppliers and block if any are short.

## Maintenance

- Update when a new product launches (new WSS code)
- Update when a vendor relationship changes (new manufacturer, supplier swap)
- Cross-reference with Odoo BOMs — the BOM is the source of truth for what components an FG requires; this map is the source of truth for WHO supplies each one
