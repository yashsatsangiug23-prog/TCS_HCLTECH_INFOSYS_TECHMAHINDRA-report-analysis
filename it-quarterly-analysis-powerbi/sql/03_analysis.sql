-- =====================================================================
-- 03_analysis.sql: the queries behind your insight note
-- Run ONE query at a time (select it in pgAdmin's Query Tool, press F5).
-- Section A = data quality (always run first). B-E = analysis.
-- =====================================================================


-- =====================================================================
-- A. DATA QUALITY: fix anything these flag before analysing
-- =====================================================================

-- A1. Coverage: how many of the 12 quarters each vendor has per metric
SELECT company_id,
       COUNT(revenue_usd_mn)      AS revenue,
       COUNT(op_margin_pct)       AS margin,
       COUNT(headcount)           AS headcount,
       COUNT(attrition_ltm_pct)   AS attrition,
       COUNT(utilization_pct)     AS utilization,
       COUNT(offshore_effort_pct) AS offshore,
       COUNT(*) FILTER (WHERE revenue_usd_mn IS NOT NULL AND source IS NULL) AS rows_missing_source
FROM quarterly_kpi
GROUP BY company_id
ORDER BY company_id;

-- A2. Suspicious jumps, which are usually typos (wrong quarter, extra zero, INR instead of USD)
SELECT company_id, fy_quarter, revenue_usd_mn, rev_growth_qoq_pct, headcount, net_adds
FROM v_kpi
WHERE ABS(rev_growth_qoq_pct) > 10
   OR ABS(100.0 * net_adds / NULLIF(headcount - net_adds, 0)) > 8
ORDER BY company_id, seq;

-- A3. Revenue-mix shares that don't add up to ~100%
SELECT * FROM v_concentration
WHERE total_share_pct NOT BETWEEN 98 AND 102
ORDER BY company_id, fy_quarter, dimension;

-- A4. Segment names you haven't mapped in segment_map.csv yet
SELECT DISTINCT company_id, dimension, segment_std
FROM v_mix_std
WHERE segment_std LIKE 'UNMAPPED:%'
ORDER BY 1, 2;


-- =====================================================================
-- B. SCORECARDS
-- =====================================================================

-- B1. LTM scorecard: the headline table for your note and dashboard
SELECT company_id,
       ltm_revenue_usd_mn,
       ltm_rev_growth_pct,     gap_rev_growth_pp,
       ltm_op_margin_pct,      gap_op_margin_pp,
       ltm_rev_per_emp_usd,    gap_rev_per_emp_pct,
       ltm_utilization_pct,    gap_utilization_pp,
       attrition_ltm_pct,      gap_attrition_pp,
       ltm_offshore_effort_pct, gap_offshore_pp,
       rank_op_margin, rank_rev_per_emp, rank_growth,
       ltm_quarters_with_data
FROM v_ltm_benchmark
ORDER BY ltm_op_margin_pct DESC NULLS LAST;

-- B2. Latest-quarter scorecard
SELECT company_id, fy_quarter,
       revenue_usd_mn, rev_growth_yoy_pct, gap_rev_growth_yoy_pp,
       op_margin_pct,  gap_op_margin_pp,
       rev_per_emp_usd, gap_rev_per_emp_pct,
       utilization_pct, gap_utilization_pp,
       attrition_ltm_pct, gap_attrition_pp,
       rank_op_margin
FROM v_benchmark
WHERE seq = (SELECT MAX(seq) FROM v_kpi WHERE revenue_usd_mn IS NOT NULL)
ORDER BY op_margin_pct DESC NULLS LAST;


-- =====================================================================
-- C. TRENDS (one column per vendor, ready to paste into Excel)
-- =====================================================================

-- C1. Operating margin trend
SELECT fy_quarter,
       MAX(op_margin_pct) FILTER (WHERE company_id = 'TCS')   AS tcs,
       MAX(op_margin_pct) FILTER (WHERE company_id = 'INFY')  AS infy,
       MAX(op_margin_pct) FILTER (WHERE company_id = 'WIPRO') AS wipro,
       MAX(op_margin_pct) FILTER (WHERE company_id = 'HCLT')  AS hclt,
       MAX(op_margin_pct) FILTER (WHERE company_id = 'TECHM') AS techm
FROM v_kpi
GROUP BY fy_quarter, seq
ORDER BY seq;

-- C2. YoY revenue growth trend (reported USD)
SELECT fy_quarter,
       MAX(rev_growth_yoy_pct) FILTER (WHERE company_id = 'TCS')   AS tcs,
       MAX(rev_growth_yoy_pct) FILTER (WHERE company_id = 'INFY')  AS infy,
       MAX(rev_growth_yoy_pct) FILTER (WHERE company_id = 'WIPRO') AS wipro,
       MAX(rev_growth_yoy_pct) FILTER (WHERE company_id = 'HCLT')  AS hclt,
       MAX(rev_growth_yoy_pct) FILTER (WHERE company_id = 'TECHM') AS techm
FROM v_kpi
GROUP BY fy_quarter, seq
ORDER BY seq;

-- C3. Headcount trend and net adds
SELECT company_id, fy_quarter, headcount, net_adds, rev_per_emp_usd
FROM v_kpi
ORDER BY company_id, seq;


-- =====================================================================
-- D. WHAT DRIVES MARGIN? (the core of your note)
-- =====================================================================

-- D1. Driver gaps side by side (LTM). Read each row as:
--     "Vendor X's margin is N pts above the median. Is it because of higher
--      utilisation, more offshore delivery, higher revenue/employee, or lower attrition?"
SELECT company_id,
       gap_op_margin_pp,
       gap_utilization_pp,
       gap_offshore_pp,
       gap_rev_per_emp_pct,
       gap_attrition_pp,
       gap_rev_growth_pp
FROM v_ltm_benchmark
ORDER BY gap_op_margin_pp DESC NULLS LAST;

-- D2. Pooled correlation of each driver with margin (all vendor-quarters).
--     Small sample (<= 60 points): treat as directional, not proof.
SELECT 'utilization_pct' AS driver,
       ROUND(CORR(utilization_pct, op_margin_pct)::numeric, 2) AS corr_with_margin,
       COUNT(*) FILTER (WHERE utilization_pct IS NOT NULL AND op_margin_pct IS NOT NULL) AS n
FROM v_kpi
UNION ALL
SELECT 'offshore_effort_pct',
       ROUND(CORR(offshore_effort_pct, op_margin_pct)::numeric, 2),
       COUNT(*) FILTER (WHERE offshore_effort_pct IS NOT NULL AND op_margin_pct IS NOT NULL)
FROM v_kpi
UNION ALL
SELECT 'rev_per_emp_usd',
       ROUND(CORR(rev_per_emp_usd, op_margin_pct)::numeric, 2),
       COUNT(*) FILTER (WHERE rev_per_emp_usd IS NOT NULL AND op_margin_pct IS NOT NULL)
FROM v_kpi
UNION ALL
SELECT 'attrition_ltm_pct',
       ROUND(CORR(attrition_ltm_pct, op_margin_pct)::numeric, 2),
       COUNT(*) FILTER (WHERE attrition_ltm_pct IS NOT NULL AND op_margin_pct IS NOT NULL)
FROM v_kpi;

-- D3. Within-vendor correlation: removes each vendor's average, so you see
--     "when a vendor's utilisation rises, does ITS margin rise?" rather than
--     "do high-utilisation vendors have high margins?". A pooled correlation can be
--     driven by one vendor; this checks whether the relationship holds over time.
WITH d AS (
    SELECT company_id,
           op_margin_pct     - AVG(op_margin_pct)     OVER (PARTITION BY company_id) AS margin_dev,
           utilization_pct   - AVG(utilization_pct)   OVER (PARTITION BY company_id) AS util_dev,
           rev_per_emp_usd   - AVG(rev_per_emp_usd)   OVER (PARTITION BY company_id) AS rpe_dev,
           attrition_ltm_pct - AVG(attrition_ltm_pct) OVER (PARTITION BY company_id) AS attr_dev
    FROM v_kpi
)
SELECT ROUND(CORR(util_dev, margin_dev)::numeric, 2) AS within_corr_utilization,
       ROUND(CORR(rpe_dev,  margin_dev)::numeric, 2) AS within_corr_rev_per_emp,
       ROUND(CORR(attr_dev, margin_dev)::numeric, 2) AS within_corr_attrition
FROM d;

-- D4. Productivity: is revenue growing faster than headcount?
--     Positive = more revenue per person (automation, pricing, pyramid), which
--     clients should expect to see shared through productivity commitments.
SELECT company_id,
       ltm_rev_growth_pct,
       ltm_headcount_growth_pct,
       ROUND(ltm_rev_growth_pct - ltm_headcount_growth_pct, 2) AS productivity_gap_pp,
       ltm_net_adds
FROM v_ltm
ORDER BY productivity_gap_pp DESC NULLS LAST;


-- =====================================================================
-- E. REVENUE MIX & CONCENTRATION
-- =====================================================================

-- E1. Vertical mix in the latest quarter that has mix data
WITH lq AS (
    SELECT MAX(q.seq) AS s
    FROM revenue_mix r JOIN quarter q ON q.fy_quarter = r.fy_quarter
)
SELECT m.company_id, m.dimension, m.segment_std, m.share_pct, m.segment_revenue_usd_mn
FROM v_mix_std m
JOIN quarter q ON q.fy_quarter = m.fy_quarter
CROSS JOIN lq
WHERE q.seq = lq.s
ORDER BY m.dimension, m.company_id, m.share_pct DESC;

-- E2. Concentration: who depends most on one vertical or geography?
WITH lq AS (
    SELECT MAX(q.seq) AS s
    FROM revenue_mix r JOIN quarter q ON q.fy_quarter = r.fy_quarter
)
SELECT c.company_id, c.dimension, c.hhi, c.top_segment_share_pct
FROM v_concentration c
JOIN quarter q ON q.fy_quarter = c.fy_quarter
CROSS JOIN lq
WHERE q.seq = lq.s
ORDER BY c.dimension, c.hhi DESC;


-- =====================================================================
-- F. BUYER LENS: what each vendor's profile means for a client
--    negotiating with them. Thresholds are simple heuristics: say so
--    in your note, and adjust them if your data suggests better cut-offs.
-- =====================================================================
SELECT company_id,
       CONCAT_WS(' | ',
         CASE WHEN gap_op_margin_pp >= 2
              THEN 'Margin above peers: room to push on rates / ask for productivity give-backs' END,
         CASE WHEN gap_op_margin_pp <= -2
              THEN 'Margin below peers: little pricing room; look for value in scope, SLAs, terms' END,
         CASE WHEN gap_rev_growth_pp <= -2
              THEN 'Growth below peers: likely hungry for new deals, so expect aggressive bids' END,
         CASE WHEN gap_utilization_pp >= 2
              THEN 'High utilisation (thin bench): check ramp-up capacity and transition timelines' END,
         CASE WHEN gap_attrition_pp >= 1.5
              THEN 'Attrition above peers: ask for key-personnel and knowledge-retention clauses' END,
         CASE WHEN gap_rev_per_emp_pct >= 5
              THEN 'High revenue per employee: richer pyramid or premium pricing; benchmark rate card closely' END
       ) AS buyer_implications
FROM v_ltm_benchmark
ORDER BY company_id;
