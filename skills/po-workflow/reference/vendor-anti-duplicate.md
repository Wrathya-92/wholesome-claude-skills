# Vendor anti-duplicate playbook

Critical safety rules for the `po-workflow` skill. Always consult before creating a `res.partner`.

## Why this matters

Taka has a history of pressing Enter on Odoo's vendor field before the existing-vendor autocomplete loads, creating duplicate partner records. The same rushed-entry reflex also produces duplicate PO records — a known problem the skill needs to prevent.

**Known incidents:**

1. **Yamanaka duplicate vendor — RESOLVED 2026-07-23. The two records were merged.**
   - **Survivor: `Yamanaka` id 874199** (active, supplier_rank 1). This is the one and only Yamanaka record — verified live in Odoo 2026-07-27, no movements lost in the merge.
   - `id 867` **no longer exists.** Odoo's partner merge deletes the loser, so 867 is not archived — it is gone. Any doc or habit that still reaches for 867 will fail to resolve.
   - ⚠️ Earlier versions of this file had this backwards (867 canonical, 874199 "the duplicate to avoid"). The merge went the other way. If you remember 867 as canonical, that memory is stale.

2. **P00144 duplicate PO (2026-03-18, IMN, $12,875).**
   - Created in Odoo but never linked to a corresponding item on the IMN Monday board (1585501332). Discovered 2026-05-20 during a Monday cross-check of the 9 IMN open POs — P00144 was the only one without a matching Monday entry.
   - Pattern is consistent with the rushed-entry problem: a PO was created against an SO that was already tracked elsewhere, producing a duplicate that fragments the audit trail.
   - Details TBD in a follow-up meeting with Taka, but the meta-lesson stands: duplicate POs are as costly as duplicate vendors. The skill should also lean on Monday cross-reference when it can.

The cost of a duplicate (vendor OR PO) is permanent ledger fragmentation: bills booked under one record, payments under another, settlement chains broken, audit trails split.

## Match-confidence rules

| Signal | Interpretation |
|---|---|
| Exact case-insensitive name match | High confidence — but still confirm with user |
| Exact match + matching address | High confidence — proceed with confirmation |
| Fuzzy match >= 80% similarity | Medium — show as candidate, do not assume |
| Tax ID matches | High confidence regardless of name |
| Phone number matches | Medium-high confidence |
| Multiple high-conf matches | DO NOT proceed — show all to user |
| Zero matches | Treat as "new vendor" branch — extra friction |

## Known aliases / typos to map

These are vendor names users may type that should map to existing canonical partners. Always check these before treating an input as "new vendor":

| User might type | Canonical partner |
|---|---|
| "Copac" / "Custom Copac" / "Custom Co Pak" / "CustomCoPak" | Custom Co-Pak (id 866) |
| "IMN" / "Intermountain" / "Intermountain Nutrition LLC" | Intermountain Nutrition (id 863) |
| "Fifth Nutra" / "Fifth Nutrisupply" / "5th Nutra" / "FNS" | Fifth Nutrisupply (id 869) |
| "Revolution" / "Revolution Print" / "Revolution Packaging" / "RPP" | Revolution Print & Packaging (id 868) |
| "Nutraself" / "Nutra-Self" / "Nutra Self" / "NS" | Nutraself (id 574179) |
| "Yamanaka" / "Yamanaka Industries" / "ヤマナカ" | `Yamanaka` (**id 874199**) — the merged survivor. id 867 no longer exists. |

Maintain this list as new aliases emerge.

## Confirmation script (use verbatim or close to it)

When ONE high-confidence match found:
```
Found existing vendor:
  [name] (id=[N])
  Address: [address or "no address"]
  Phone: [phone or "no phone"]
  Past purchases: [supplier_rank]

Use this vendor? Type YES to confirm, or NO to search again.
```

When MULTIPLE matches:
```
Multiple vendors found that could match "[user input]". Please pick:

  1. [name] (id=[N]) — [address] — [supplier_rank] past POs
  2. [name] (id=[N]) — [address] — [supplier_rank] past POs
  ...
  0. None of these (create new)

Reply with the number.
```

When NO matches found:
```
No existing vendor matches "[user input]".

Before creating a new one, double-check the spelling — the duplicate problem usually starts here.

Variants I tried: [list aliases tested].

Want to create a NEW vendor with these details from the receipt?
  Name: [exact name from receipt]
  Address: [address lines, comma-separated]
  Phone: [phone if visible]
  Tax ID: [if visible]
  Country: [country if shown]

Type YES to create, or paste the corrected vendor name to search again.
```

## NEVER do

- Use single-character confirmation ("y" alone) for vendor creation. Require "YES" or full name.
- Create a vendor without showing the user the exact name + address that will be used.
- Match on partial name without checking the alias table first.
- Assume "the vendor on the receipt" matches "the vendor I just searched" — they're often slightly different.

## Always do

- Show supplier_rank as a tiebreaker — duplicates with rank 0 are usually the bad copy.
- Note when a user is creating a vendor that has fewer than 3 fields filled (no address, no phone) — that's a sign of a rushed entry, push back.
- Surface duplicates to Sebastian when you detect them in find_partner results.
