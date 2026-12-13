# Indian IT Services Vendor Benchmark (Q2 FY27)

Benchmarks **TCS, Infosys, HCLTech, Wipro and Tech Mahindra** on operating KPIs against the peer median, from the point of view of an **enterprise client buying from these vendors**. The KPIs are operating margin, revenue per employee, utilisation, attrition, growth and revenue mix. Built with company disclosures, SQL and Power BI.

**Read the report:** [One-page insight note (PDF)](report/One_Page_Note_IT_Vendor_Benchmark.pdf)

![Scorecard](dashboard/Dashboard_Page1_Scorecard.jpg)
![Trends and revenue mix](dashboard/Dashboard_Page2_Trends_Mix.jpg)

## Key findings (Q2 FY27, Jul–Sep 2026)

1. **A 9-point margin spread.** TCS (24.0%) and Infosys (21.0%) sit well above the 18.2% peer median. Wipro (16.5%) and Tech Mahindra (14.8%) sit below it.
2. **Utilisation doesn't explain margin.** Tech Mahindra has the highest utilisation (88.9%) but the lowest margin. Revenue per employee explains part of the gap: about $44k at the two laggards versus $51–65k at the other three.
3. **The fastest grower is catching up.** Tech Mahindra grew 6.8% year on year (peer median 2.2%) and raised its margin from 12.1% to 14.8%.
4. **Portfolio concentration differs sharply.** Tech Mahindra earns 46.5% of revenue from technology, media and communications clients. BFSI is the largest vertical for Wipro, TCS and Infosys.

| Vendor | Op. margin % | Gap vs median (pp) | Revenue / employee (USD) | Utilisation % | Attrition LTM % | YoY growth % |
|---|---|---|---|---|---|---|
| TCS | 24.0 | +5.8 | $51,112 | n/d | 13.3 | 2.4 |
| Infosys | 21.0 | +2.8 | $61,887 | 85.4 | 12.7 | 1.4 |
| HCLTech | 18.2 | 0.0 | $64,670 | n/d | 12.8 | 2.2 |
| Wipro | 16.5 | −1.7 | $44,201 | 83.4 | 13.8 | 0.3 |
| Tech Mahindra | 14.8 | −3.4 | $44,503 | 88.9 | 11.7 | 6.8 |
| **Peer median** | **18.2** | – | **$51,112** | **85.4** | **12.8** | **2.2** |

The [report](report/One_Page_Note_IT_Vendor_Benchmark.pdf) covers what this means for buyers, plus the methodology and caveats.

## Repository structure

```
├── report/      One-page insight note (PDF + Word)
├── dashboard/   Power BI report (.pbix) and screenshots of both pages
├── data/        Cleaned KPI and revenue-mix data used by the dashboard (CSV + Excel)
│   └── raw_templates/   Input templates for the full 12-quarter SQL pipeline
├── sql/         PostgreSQL schema, KPI views (peer medians, gaps) and analysis queries
├── sources/     Q2 FY27 company disclosures (fact sheets, datasheets, results filings)
└── docs/        Power BI build guide, insight-note template, original project plan
```

## Method

- **Data:** Q2 FY27 company disclosures: Infosys Fact Sheet, TCS results deck, HCLTech results filing, Wipro Analyst Datasheet and Tech Mahindra Datasheet. Every row in `data/kpi_data.csv` cites its source and notes how the metric is defined.
- **Peer median** = median of the five vendors. **Revenue per employee** = quarterly revenue × 4 / closing headcount.
- **Definitions differ between vendors:**
  - Wipro figures are for its IT Services segment.
  - TCS margins exclude exceptional items.
  - HCLTech's margin is EBIT.
  - TCS and HCLTech don't disclose utilisation.
  - Tech Mahindra's USD figures are a convenience translation.
- With only five vendors, the findings are directional rather than statistical.

## Tools

Power BI Desktop · PostgreSQL · Excel

*Author: Yash Satsangi · December 2026*
