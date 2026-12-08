# Spray Diary & MRL Compliance Log

An offline Android app that keeps the spray diary an export buyer or GAP auditor asks for. Log
every spray on a block as it happens — product, active ingredient, registration number, date,
dose, water, target, operator — and the app works out when each spray's **pre-harvest interval
(PHI)** runs out, **warns before you log a spray that would land a planned harvest inside its
PHI**, checks the label limits and the buyer's prohibited list, compares the lab's residue
results with the **MRL** you enter for the destination market, and hands you a
**residue-compliance report per harvest lot**, plus CSVs, to send.

Part of [Open MSME](https://sreenivas-sadhu-prabhakara.github.io/openmsme/) · explainer site:
<https://sreenivas-sadhu-prabhakara.github.io/spray-diary-mrl-compliance-log/>

## What it does

- **Products** — trade name, active ingredient(s), the label's PHI in days (required),
  registration number as printed (CIB&RC in India, FPA in the Philippines), and, if you enter
  them, the label's maximum dose (ml or g per litre of spray, per acre or per hectare), maximum
  sprays per crop cycle, minimum days between sprays, and crops on the label.
- **Blocks** — one crop cycle on one plot: crop, variety, season, area in acres or hectares, and
  the active ingredients the buyer does not accept.
- **Spray diary** — every spray with date, product, dose, litres of spray solution, target,
  operator, equipment, weather and notes. The product's details are copied into the record, so
  editing the product list later never rewrites history. The product used on the block is worked
  out exactly (dose × litres, or dose × area with acre↔hectare conversion done in integers).
- **Planning warning** — while you fill in a spray, the app shows the first harvest date after
  it, and names every planned or harvested lot that would fall inside its PHI and by how many
  days. It still lets you record the spray: the diary must show what really happened.
- **Harvest lots** — one per harvest or picking (multi-pick crops like chilli or okra get one
  lot per picking). Each lot is checked against every spray on the block **up to and including
  its harvest day**; sprays after it are left out.
- **Checks per lot** — PHI breaches (with days early), dose over the label maximum, more sprays
  than the label allows, sprays closer than the label interval, a crop not on the label, a
  buyer-prohibited active, and missing registration number / operator / target. Breaches make
  the lot **NOT COMPLIANT**, missing details make it **CHECK**, otherwise **COMPLIANT**.
- **Residue results** — each line of the lab report: active, mg/kg found (or not detected), the
  MRL and where it comes from (EU, Codex, FSSAI, the buyer…). A result over the MRL is a breach;
  a detection with no MRL entered, or a residue of an active that is not in the diary, is
  flagged for checking. Residues and MRLs are held in ten-thousandths of a mg/kg, so `0.01`
  against `0.01` is equal, never "slightly over".
- **"Can I harvest on…?"** — type any date on a block and see the verdict before you plan.
- **Export** — a plain-text lot report (grower and GAP number, block, lot, verdict and reasons,
  PHI table, every spray in full, residue table, signature lines), a sprays CSV with the PHI
  check, and a residues CSV, through the phone's share sheet.

Worked example (also on the explainer page and in `test/fixtures.dart`; product names, actives
and limits are made up): 2.5 acres of grapes, block B-3. Fungicide A (PHI 30 d) on 5 and 20
January at 2 ml/L × 400 L = 800 ml each; Fungicide C (PHI 14 d) on 10 February at 450 g/ha =
**455.271 g** for 1.0117 ha; Insecticide B (PHI 7 d) on 2 March at 250 ml/acre = 625 ml. Every
PHI clears on **9 March**. Lot G-01 planned for 6 March is **NOT COMPLIANT** — Insecticide B
is 3 days early, and the spray form said so before the spray was logged. Lot G-02 on 12 March
with Active B at 0.008 mg/kg against an MRL of 0.01 is **COMPLIANT**.

## Who it's for

Export-oriented growers, farmer producer organisations (FPOs) and packhouses in India and the
Philippines who must show a buyer, an exporter or a GAP auditor a spray record for every lot —
grapes, pomegranate, mango, chilli, okra, banana, pineapple and the like. Built for a phone in
the field: large type, big buttons, no account.

## The named rules it implements

| Rule / standard | What the app does with it | What is left to you |
| --- | --- | --- |
| **Product label** — waiting period / PHI, dose, crops (registered under the **Insecticides Act, 1968** and **Insecticides Rules, 1971** in India via CIB&RC; under **Presidential Decree No. 1144** via the **Fertilizer and Pesticide Authority** in the Philippines) | Records the registration number; checks every harvest against the PHI; checks dose, number of sprays, interval and crop against the label figures you enter | Copying the figures correctly from the current label. The app holds no product database |
| **Buyer / GLOBALG.A.P. Integrated Farm Assurance**, **PhilGAP** (Bureau of Plant Industry) — plant protection records | Keeps the record fields auditors ask for (product, active, reg. no., date, dose, water, target, operator, equipment, weather) and flags missing ones; buyer-prohibited actives per block | Your certification body's checklist; any extra fields your buyer requires |
| **MRLs** — EU **Regulation (EC) No 396/2005**, **Codex Alimentarius** pesticide MRLs, India's **Food Safety and Standards (Contaminants, Toxins and Residues) Regulations, 2011**, an importer's own limits | Compares each residue result with the MRL you enter, exactly; records the source | The MRL for that crop and market — **check the current list**; limits change. None is built in |
| **APEDA** export residue monitoring and traceability (e.g. GrapeNet for grapes to the EU) | Produces the per-lot spray record and residue table the exporter asks for | Registration and sample submission with APEDA / the exporter |

No PHI, dose, MRL or prohibited list is presented as law: every one is a figure you enter.

## Install and run

Flutter 3.44 or newer with Dart 3.12.

```sh
flutter pub get
flutter run                 # on a connected Android phone or emulator

flutter test                # PHI, label checks, residues, report, CSV, widget flow
flutter analyze
dart format --output=none --set-exit-if-changed .

flutter build apk --release
```

Layout:

```
lib/domain/   pure Dart, no Flutter imports (a test enforces it)
  dates.dart       yyyy-mm-dd days and whole-day arithmetic
  decimal.dart     exact fixed-point doses/areas/residues; acre↔hectare ratio
  model.dart       products, blocks, sprays, lots, residue results; validation; JSON
  compliance.dart  PHI, label and buyer checks, residues, planning warning, verdict
  report.dart      lot report, sprays CSV, residues CSV
lib/data/     one JSON document in shared_preferences
lib/ui/       screens
test/         unit tests per rule + widget test of the whole flow
docs/         explainer site (GitHub Pages)
```

Dependencies: `shared_preferences` (keep the diary on the phone) and `share_plus` (hand the
report or CSV to your own email, chat or printer app). Nothing else at runtime.

## Scope and accuracy — what it does NOT do

- **No product or MRL database.** PHIs, label doses and MRLs are entered by you from the label
  and the market's current list. The app cannot tell you if a figure is wrong or out of date,
  and it never fills one in.
- **It does not predict residues.** A cleared PHI does not prove a residue will be under the
  MRL; only a lab test does. The residue check is only as good as the results you enter.
- **PHI is counted in whole calendar days**: a spray on day D with a 7-day PHI clears on D + 7.
  A spray on the harvest day itself is counted against that harvest (the diary does not record
  which came first), so only a 0-day PHI clears it.
- **Label limits are per product, per block** — maximum sprays and minimum interval are
  counted for the same product on the same block, not per active ingredient or per resistance
  group (FRAC/IRAC), and not across blocks.
- **Whole-block sprays.** The product used is worked out for the block's full area; record a
  partial spray as its own block or note it.
- **Tank mixes** are logged as one spray per product on the same day.
- **Registration and GAP numbers are recorded as declared**, never verified with CIB&RC, FPA,
  GLOBALG.A.P., BPI or APEDA.
- **No cloud, no sync, no backup.** The diary lives on one phone. Share each report and the
  diary CSV; if the phone is lost, so is the diary. A corrupt stored diary is set aside under a
  separate key rather than overwritten.
- **No direct printing or PDF.** The report is plain text for the share sheet.
- **English interface, Android only** (iOS was not built or tested). Names in the worked example
  are made up.
- Calls made while building: the planning warning names any lot from the spray date up to the
  day before the PHI clears, planned or already harvested, so a back-dated spray shows the harm
  too. A block's season label is free text; start a new block for a new crop cycle so label
  spray counts restart.

MIT licensed.
