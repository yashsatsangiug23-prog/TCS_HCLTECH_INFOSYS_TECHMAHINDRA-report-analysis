# Power BI Build Guide

Goal: a **5-page report** that a sourcing consultant could put in front of a client. Every page title should state the insight ("Infosys leads on margin, driven by utilisation"), not just a label ("Margin chart").

---

## 1. Connect & load

1. Power BI Desktop → **Get Data → PostgreSQL database**
   - Server: `localhost` · Database: `vendor_bench` · Mode: **Import**
   - Sign in with your PostgreSQL user (Database tab).
2. Select these 5 objects:
   - `company`, `quarter` (dimension tables)
   - `v_benchmark` (vendor × quarter facts with peer medians and gaps)
   - `v_ltm_benchmark` (LTM scorecard)
   - `v_mix_std` (revenue mix)
3. **If the PostgreSQL connector gives you trouble:** in pgAdmin, run `SELECT * FROM v_benchmark;` (and the same for the other views), export each result to CSV, and load those with Get Data → Text/CSV instead. The rest of this guide is the same.

## 2. Model (Model view)

Create these relationships (one-to-many, single direction):

| From (one) | To (many) |
|---|---|
| `company[company_id]` | `v_benchmark[company_id]`, `v_ltm_benchmark[company_id]`, `v_mix_std[company_id]` |
| `quarter[fy_quarter]` | `v_benchmark[fy_quarter]`, `v_mix_std[fy_quarter]` |

Then:
- Select `quarter[fy_quarter]` → **Column tools → Sort by column → `seq`**. Without this, quarters sort alphabetically (Q1FY25, Q1FY26, …).
- Use `company[company_name]` and `quarter[fy_quarter]` in visuals, not the columns from the views.
- Hide the `seq` and `*_id` columns in report view to keep the field list clean.

## 3. Measures

Create a blank table called `_Measures` (Home → Enter data → OK) and add the measures there:

```DAX
Revenue (USD mn) = SUM ( v_benchmark[revenue_usd_mn] )

Op Margin % =
DIVIDE (
    SUM ( v_benchmark[ebit_usd_mn] ),
    CALCULATE ( SUM ( v_benchmark[revenue_usd_mn] ), NOT ISBLANK ( v_benchmark[op_margin_pct] ) )
) * 100

Rev per Employee (USD) = AVERAGE ( v_benchmark[rev_per_emp_usd] )
Utilisation % = AVERAGE ( v_benchmark[utilization_pct] )
Attrition LTM % = AVERAGE ( v_benchmark[attrition_ltm_pct] )
Offshore Effort % = AVERAGE ( v_benchmark[offshore_effort_pct] )
YoY Growth % = AVERAGE ( v_benchmark[rev_growth_yoy_pct] )

-- Peer median across all 5 vendors, ignoring the company slicer
Peer Median Margin % = MEDIANX ( ALL ( 'company' ), [Op Margin %] )
Peer Median Rev per Employee = MEDIANX ( ALL ( 'company' ), [Rev per Employee (USD)] )
Peer Median Utilisation % = MEDIANX ( ALL ( 'company' ), [Utilisation %] )

Margin Gap vs Peers (pp) = [Op Margin %] - [Peer Median Margin %]
```

Format: % measures to 1 decimal place, Rev per Employee as whole-number currency ($).

**Metric switcher (field parameter):** Modeling → **New parameter → Fields**. Name it `Metric` and add `Op Margin %`, `Rev per Employee (USD)`, `Utilisation %`, `Attrition LTM %`, `YoY Growth %`. Tick "Add slicer to this page". One line chart then shows any metric.

## 4. Pages

Give each vendor a fixed colour and use it on every page (Format → Data colours).

### Page 1: Executive Scorecard
- **Title (text box):** your headline finding.
- **Table** from `v_ltm_benchmark`: company_name, ltm_revenue_usd_mn, ltm_rev_growth_pct, ltm_op_margin_pct, gap_op_margin_pp, ltm_rev_per_emp_usd, ltm_utilization_pct, attrition_ltm_pct.
  - Conditional formatting → **background colour** on each `gap_*` column: green above 0, red below 0. **Reverse it for attrition**, where lower is better.
- **Clustered bar:** company_name × `gap_op_margin_pp`, sorted descending. This is the quickest way to see who beats the median.
- **3 cards:** peer median LTM margin, peer median revenue/employee, peer median attrition.

### Page 2: Trends
- `Metric` slicer (field parameter).
- **Line chart:** X = `quarter[fy_quarter]`, Y = `Metric`, Legend = company_name.
- **"Vendor vs peer median" line chart:** single-select company slicer. Line chart with Y = `Op Margin %` and `Peer Median Margin %`. Format the median line as dashed grey.

### Page 3: What drives margin
- **Scatter:** X = `Utilisation %`, Y = `Op Margin %`, Size = `Revenue (USD mn)`, Legend = company_name, Details = fy_quarter.
  - Optional: put `fy_quarter` on the **Play axis** to animate 12 quarters. It works well in an interview demo.
- **Scatter 2:** X = `Rev per Employee (USD)`, Y = `Op Margin %`.
- **Table:** driver gaps from `v_ltm_benchmark` (query D1 columns), with the same green/red formatting.
- **Text box:** the correlation results from query D2/D3, in one sentence each.

### Page 4: Revenue mix
- Page filter on `v_mix_std[fy_quarter]` = latest quarter with mix data.
- **100% stacked bar:** Y = company_name, X = `share_pct`, Legend = `segment_std`, visual filter `dimension = vertical`.
- Same visual for `dimension = geography`.
- **Table:** company, HHI, top segment share. Copy these from query E2 or load `v_concentration` too.

### Page 5: Buyer lens & methodology
- **Buyer implications:** 1 text box per vendor using query F's output, rewritten in your own words.
- **Methodology:** sources, the 12-quarter period, LTM definition, which metrics are missing for which vendor, definition differences (attrition basis, Wipro IT Services segment), and "median includes the vendor itself".

## 5. Finish
- View → **Themes**: pick one clean theme. Keep it to 2–3 colours plus the vendor colours.
- File → Export → **PDF** (for your portfolio / interview), and take screenshots for GitHub/LinkedIn.
- Save the `.pbix` and be ready to open it live in an interview.
