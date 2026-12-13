# Power BI in 30 minutes (2 pages)

Use the two clean CSVs, not the Excel workbook: `quick/kpi_data.csv` and `quick/mix_data.csv`.

## 1. Load (3 min)
1. Power BI Desktop → **Get data → Text/CSV** → `kpi_data.csv` → **Load**.
2. Repeat for `mix_data.csv`.
3. In **Table view**, check that `revenue_usd_mn`, `op_margin_pct`, `headcount`, `utilization_pct`, `attrition_ltm_pct`, `offshore_pct` and `share_pct` show as numbers. If one shows as text, select the column → Column tools → Data type → Decimal number.
4. Select `kpi_data[fy_quarter]` → Column tools → **Sort by column → seq**.

## 2. Measures (5 min)
Home → **New measure**, one at a time:

```DAX
Revenue = SUM ( kpi_data[revenue_usd_mn] )
Op Margin % = AVERAGE ( kpi_data[op_margin_pct] )
Utilisation % = AVERAGE ( kpi_data[utilization_pct] )
Attrition % = AVERAGE ( kpi_data[attrition_ltm_pct] )
Rev per Employee = DIVIDE ( SUM ( kpi_data[revenue_usd_mn] ) * 4 * 1000000, SUM ( kpi_data[headcount] ) )
Peer Median Margin = MEDIANX ( ALL ( kpi_data[company_name] ), [Op Margin %] )
Margin Gap (pp) = [Op Margin %] - [Peer Median Margin]
```

## 3. Page 1: "Scorecard" (12 min)
- **Page filter:** drag `fy_quarter` into *Filters on this page* and tick only **Q2FY27**.
- **Title text box:** your headline, e.g. "Tech Mahindra trails Wipro on margin despite higher utilisation".
- **Table:** company_name, Revenue, Op Margin %, Margin Gap (pp), Rev per Employee, Utilisation %, Attrition %.
  - Conditional formatting on Margin Gap: Background colour → Rules → >0 green, <0 red.
- **Clustered bar chart:** Y = company_name, X = Margin Gap (pp). Turn on data labels.
- **Card:** Peer Median Margin.

## 4. Page 2: "Drivers & Mix" (10 min)
- **Scatter chart:** X = Utilisation %, Y = Op Margin %, Legend = company_name, Size = Revenue, with a page filter of fy_quarter = Q2FY27.
  - Optional: remove the page filter and put `fy_quarter` on the **Play axis** to animate 6 quarters.
- **Line chart:** X = fy_quarter, Y = Op Margin %, Legend = company_name. Use a visual-level filter so this one shows all quarters.
- **100% stacked bar:** Y = `mix_data[company_id]`, X = share_pct, Legend = segment_std, with a visual filter of dimension = vertical.

## 5. Save (2 min)
- **File → Save as** `IT_Vendor_Benchmark.pbix`.
- **File → Export → PDF**, and take a screenshot of each page for GitHub/LinkedIn.

---

## Resume bullet
> **Indian IT Services Vendor Benchmarking** | *Excel, Power BI*
> - Benchmarked the **top 5 Indian IT providers** (TCS, Infosys, HCLTech, Wipro, Tech Mahindra) on **7 operating KPIs** (margin, utilisation, attrition, offshore mix, revenue/employee, growth, revenue mix) against the peer median, using Q2 FY27 company disclosures and normalising differences in how vendors define each metric.
> - Found a **9-pt operating-margin spread** explained by scale and pricing rather than utilisation (the most-utilised vendor had the lowest margin); built a Power BI scorecard and a one-page note on negotiation, subcontracting and delivery-risk implications for enterprise buyers.
