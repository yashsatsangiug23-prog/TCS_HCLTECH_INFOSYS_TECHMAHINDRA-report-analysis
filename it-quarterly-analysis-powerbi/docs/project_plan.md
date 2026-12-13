# Indian IT Services Vendor Benchmarking

Compare TCS, Infosys, Wipro, HCLTech and Tech Mahindra over **12 quarters (Q3 FY24 – Q2 FY27)** on operating KPIs, show each against the peer median, and explain what drives the differences in cost and margin, from the point of view of a **client buying from these vendors**. That buyer angle is what makes this a sourcing-advisory project rather than an equity-research one.

```
vendor-benchmarking/
├── data/
│   ├── companies.csv         5 vendors (done)
│   ├── quarters.csv          12 fiscal quarters with dates (done)
│   ├── quarterly_kpis.csv    ← YOU FILL: 60 rows, one per vendor-quarter
│   ├── revenue_mix.csv       ← YOU FILL: % revenue by vertical / geography
│   └── segment_map.csv       ← YOU FILL: map each vendor's segment names to a standard list
├── sql/
│   ├── 01_schema_and_load.sql
│   ├── 02_views.sql          derived KPIs, peer medians, gaps, LTM averages
│   └── 03_analysis.sql       the queries behind your insights
└── docs/
    ├── powerbi_build_guide.md
    └── insight_note_template.md
```

---

## 7-day plan

| Day | Do | Output |
|---|---|---|
| 1 | Download the 12 quarterly fact sheets / investor presentations for each vendor (60 PDFs; the latest quarter's deck usually shows 5–8 quarters of history, which saves time). Record which metrics each vendor discloses (matrix below). | PDFs + availability matrix |
| 2–3 | Fill `quarterly_kpis.csv`, then `revenue_mix.csv` (vertical + geography) and `segment_map.csv`. Put the PDF name and page in `source`. | Clean data |
| 4 | Install PostgreSQL + pgAdmin, run `01` → `02` → `03`, sanity-check the numbers. | Working database |
| 5 | Build the Power BI report (`docs/powerbi_build_guide.md`). | 4-page dashboard |
| 6 | Write the one-page insight note (`docs/insight_note_template.md`). | 1-page PDF |
| 7 | Polish, screenshot the dashboard, push to GitHub, add to your resume. | Portfolio-ready |

---

## Data guide: what to collect and how

**Use the same rules for every vendor.** Normalising definitions is the actual benchmarking skill, and interviewers will ask about it.

| Column | What to enter | Rules |
|---|---|---|
| `revenue_usd_mn` | Quarterly revenue in **USD million**, as reported | Every vendor reports USD revenue. Use **reported** USD, not constant currency. For Wipro, use the **IT Services** segment, not consolidated, and say so in `notes`. |
| `op_margin_pct` | Operating / EBIT margin %, e.g. `24.5` | Use the vendor's headline operating (EBIT) margin. Write the exact label they use in `notes` (e.g. "EBIT margin", "IT services operating margin"). |
| `headcount` | Total employees at quarter end | Closing headcount. |
| `attrition_ltm_pct` | Last-twelve-month attrition % | Vendors differ: voluntary vs. total, IT services vs. whole company. Record which one in `notes`. |
| `utilization_pct` | Utilisation % | **Not every vendor discloses this every quarter.** If it's missing, leave it **blank, never 0**. If two versions are given, pick "excluding trainees" consistently. |
| `offshore_effort_pct` | % of effort (or revenue) delivered offshore | Same rule: blank if not disclosed. Note whether it's effort-based or revenue-based. |
| `source` | e.g. `INFY_Q2FY27_factsheet.pdf p3` | Every row needs one. This is your audit trail. |

Format numbers as plain values: `24.5` not `24.5%`, `13,450` → `13450`.

**Editing in Excel:** you can fill the CSVs in Excel. Save with *File → Save As → CSV (Comma delimited)* and keep the file names. **Don't open and re-save `quarters.csv` or `companies.csv`.** Excel reformats the dates and the load will fail. Don't delete rows from `quarterly_kpis.csv` either, even ones you can't fill.

**Fiscal quarters:** all five vendors use an April–March year. Q1 FY27 = Apr–Jun 2026, and Q2 FY27 (Jul–Sep 2026) is the latest reported. Q3 FY27 results come out mid-January 2027; add them if you're still working on this then.

### Availability matrix (fill on Day 1)
| Metric | TCS | INFY | WIPRO | HCLT | TECHM |
|---|---|---|---|---|---|
| Revenue (USD) | | | | | |
| Operating margin | | | | | |
| Headcount | | | | | |
| Attrition (LTM) | | | | | |
| Utilisation | | | | | |
| Offshore mix | | | | | |
| Revenue by vertical | | | | | |
| Revenue by geography | | | | | |

Put gaps in the methodology section of your note. "Utilisation isn't disclosed by X, so that driver is assessed on 3 of 5 vendors" is exactly the caveat a real benchmarking report states.

### revenue_mix.csv
One row per vendor × quarter × segment. `dimension` must be `vertical`, `geography` or `service_line`.
```
INFY,Q2FY27,vertical,Financial Services,27.8
INFY,Q2FY27,geography,North America,57.9
```
(Illustrative numbers. Enter the real ones.)

You need only the **latest 4 quarters** for mix. Mix changes slowly, so 12 quarters isn't worth the effort.

### segment_map.csv: normalisation
Each vendor names its industry segments differently. Map every `segment_reported` to one of these `segment_std` values:

**Verticals:** `BFSI`, `Retail & CPG`, `Manufacturing`, `Communications & Media`, `Technology & Services`, `Life Sciences & Healthcare`, `Energy & Utilities`, `Public Sector`, `Other`
**Geographies:** `North America`, `Europe (incl. UK)`, `India`, `Rest of World`

```
TCS,vertical,BFSI,BFSI
INFY,vertical,Financial Services,BFSI
TCS,vertical,Consumer Business,Retail & CPG
```
Check these names against the actual fact sheets. Segment names change over time, so add a row for every name you see.

---

## Resume bullets (fill in after you've built it)
- Built a benchmarking database of **5 leading Indian IT service providers** across **12 quarters** and **[8] operating KPIs** (utilisation, attrition, offshore mix, revenue/employee, margin), normalising inconsistent vendor disclosures, in PostgreSQL.
- Built a Power BI dashboard benchmarking each provider against the peer median and found **[insight, e.g., "a X-pt utilisation gap explains most of the Y-pt margin spread"]**, summarised in a one-page note on implications for enterprise buyers.
