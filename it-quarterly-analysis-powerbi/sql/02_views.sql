-- =====================================================================
-- 02_views.sql: derived KPIs and benchmarks (PostgreSQL)
-- Plain SQL: runs in pgAdmin or psql. Re-run after reloading data.
--
-- Views:
--   v_kpi            per vendor-quarter KPIs + derived metrics
--   v_peer_median    peer median of each KPI, per quarter
--   v_benchmark      v_kpi + gap to peer median + rank, per quarter
--   v_ltm            last-twelve-months (latest 4 quarters) per vendor
--   v_ltm_benchmark  v_ltm + gap to peer median + rank   <- main scorecard
--   v_mix_std        revenue mix mapped to standard segments
--   v_concentration  revenue concentration (HHI) by vertical / geography
--
-- NOTE: keep all 60 rows in quarterly_kpis.csv (blank cells are fine).
-- The lag calculations assume one row per vendor per quarter.
-- =====================================================================

-- ---------------------------------------------------------------------
-- v_kpi: base KPIs plus derived metrics
-- ---------------------------------------------------------------------
CREATE OR REPLACE VIEW v_kpi AS
SELECT
    k.company_id,
    k.fy_quarter,
    q.seq,
    q.quarter_end,
    k.revenue_usd_mn,
    k.op_margin_pct,
    k.headcount,
    k.attrition_ltm_pct,
    k.utilization_pct,
    k.offshore_effort_pct,
    -- EBIT in USD mn
    ROUND(k.revenue_usd_mn * k.op_margin_pct / 100, 2)                         AS ebit_usd_mn,
    -- Net hiring in the quarter
    k.headcount - LAG(k.headcount) OVER w                                      AS net_adds,
    -- Annualised revenue per employee (USD), on average headcount for the quarter
    ROUND( (k.revenue_usd_mn * 4 * 1000000)
           / NULLIF(COALESCE((k.headcount + LAG(k.headcount) OVER w) / 2.0,
                             k.headcount), 0), 0)                              AS rev_per_emp_usd,
    -- Reported-USD growth rates
    ROUND(100 * (k.revenue_usd_mn / NULLIF(LAG(k.revenue_usd_mn, 1) OVER w, 0) - 1), 2) AS rev_growth_qoq_pct,
    ROUND(100 * (k.revenue_usd_mn / NULLIF(LAG(k.revenue_usd_mn, 4) OVER w, 0) - 1), 2) AS rev_growth_yoy_pct
FROM quarterly_kpi k
JOIN quarter q ON q.fy_quarter = k.fy_quarter
WINDOW w AS (PARTITION BY k.company_id ORDER BY q.seq);

-- ---------------------------------------------------------------------
-- v_peer_median: median across the 5 vendors, per quarter.
-- The median includes the vendor itself (standard for a small peer set).
-- NULLs (undisclosed) are ignored; n_* shows how many vendors were used.
-- ---------------------------------------------------------------------
CREATE OR REPLACE VIEW v_peer_median AS
SELECT
    fy_quarter,
    ROUND((PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY op_margin_pct))::numeric, 2)       AS med_op_margin_pct,
    ROUND((PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY rev_per_emp_usd))::numeric, 0)     AS med_rev_per_emp_usd,
    ROUND((PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY utilization_pct))::numeric, 2)     AS med_utilization_pct,
    ROUND((PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY attrition_ltm_pct))::numeric, 2)   AS med_attrition_ltm_pct,
    ROUND((PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY offshore_effort_pct))::numeric, 2) AS med_offshore_effort_pct,
    ROUND((PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY rev_growth_yoy_pct))::numeric, 2)  AS med_rev_growth_yoy_pct,
    COUNT(op_margin_pct)       AS n_margin,
    COUNT(utilization_pct)     AS n_utilization,
    COUNT(offshore_effort_pct) AS n_offshore
FROM v_kpi
GROUP BY fy_quarter;

-- ---------------------------------------------------------------------
-- v_benchmark: each vendor-quarter vs the peer median
-- gap_*_pp = percentage-point gap; gap_rev_per_emp_pct = % above/below median
-- ---------------------------------------------------------------------
CREATE OR REPLACE VIEW v_benchmark AS
SELECT
    k.*,
    m.med_op_margin_pct,
    m.med_rev_per_emp_usd,
    m.med_utilization_pct,
    m.med_attrition_ltm_pct,
    m.med_offshore_effort_pct,
    m.med_rev_growth_yoy_pct,
    k.op_margin_pct       - m.med_op_margin_pct                                 AS gap_op_margin_pp,
    ROUND(100 * (k.rev_per_emp_usd / NULLIF(m.med_rev_per_emp_usd, 0) - 1), 1) AS gap_rev_per_emp_pct,
    k.utilization_pct     - m.med_utilization_pct                               AS gap_utilization_pp,
    k.attrition_ltm_pct   - m.med_attrition_ltm_pct                             AS gap_attrition_pp,
    k.offshore_effort_pct - m.med_offshore_effort_pct                           AS gap_offshore_pp,
    k.rev_growth_yoy_pct  - m.med_rev_growth_yoy_pct                            AS gap_rev_growth_yoy_pp,
    RANK() OVER (PARTITION BY k.fy_quarter ORDER BY k.op_margin_pct   DESC NULLS LAST) AS rank_op_margin,
    RANK() OVER (PARTITION BY k.fy_quarter ORDER BY k.rev_per_emp_usd DESC NULLS LAST) AS rank_rev_per_emp,
    RANK() OVER (PARTITION BY k.fy_quarter ORDER BY k.attrition_ltm_pct ASC NULLS LAST) AS rank_attrition_low_is_best
FROM v_kpi k
JOIN v_peer_median m ON m.fy_quarter = k.fy_quarter;

-- ---------------------------------------------------------------------
-- v_ltm: last twelve months = the latest 4 quarters that have data,
-- compared with the 4 quarters before that.
-- ---------------------------------------------------------------------
CREATE OR REPLACE VIEW v_ltm AS
WITH latest AS (
    SELECT MAX(q.seq) AS max_seq
    FROM quarterly_kpi k
    JOIN quarter q ON q.fy_quarter = k.fy_quarter
    WHERE k.revenue_usd_mn IS NOT NULL
),
win AS (
    SELECT v.*,
           l.max_seq,
           CASE WHEN v.seq >  l.max_seq - 4 THEN 'LTM'
                WHEN v.seq >  l.max_seq - 8 THEN 'PRIOR_LTM'
           END AS period
    FROM v_kpi v
    CROSS JOIN latest l
),
agg AS (
    SELECT
        company_id,
        SUM(revenue_usd_mn) FILTER (WHERE period = 'LTM')                       AS ltm_revenue_usd_mn,
        SUM(revenue_usd_mn) FILTER (WHERE period = 'PRIOR_LTM')                 AS prior_ltm_revenue_usd_mn,
        -- revenue-weighted margin
        SUM(revenue_usd_mn * op_margin_pct) FILTER (WHERE period = 'LTM')
          / NULLIF(SUM(revenue_usd_mn) FILTER (WHERE period = 'LTM'
                                                 AND op_margin_pct IS NOT NULL), 0) AS ltm_op_margin_pct,
        AVG(headcount)           FILTER (WHERE period = 'LTM')                  AS ltm_avg_headcount,
        MAX(headcount)           FILTER (WHERE seq = max_seq)                   AS headcount_latest,
        SUM(net_adds)            FILTER (WHERE period = 'LTM')                  AS ltm_net_adds,
        AVG(utilization_pct)     FILTER (WHERE period = 'LTM')                  AS ltm_utilization_pct,
        AVG(offshore_effort_pct) FILTER (WHERE period = 'LTM')                  AS ltm_offshore_effort_pct,
        -- attrition is already reported as LTM, so take the latest value
        MAX(attrition_ltm_pct)   FILTER (WHERE seq = max_seq)                   AS attrition_ltm_pct,
        COUNT(revenue_usd_mn)    FILTER (WHERE period = 'LTM')                  AS ltm_quarters_with_data
    FROM win
    GROUP BY company_id
)
SELECT
    company_id,
    ltm_revenue_usd_mn,
    ROUND(100 * (ltm_revenue_usd_mn / NULLIF(prior_ltm_revenue_usd_mn, 0) - 1), 2) AS ltm_rev_growth_pct,
    ROUND(ltm_op_margin_pct, 2)                                                     AS ltm_op_margin_pct,
    ROUND(ltm_revenue_usd_mn * 1000000 / NULLIF(ltm_avg_headcount, 0), 0)          AS ltm_rev_per_emp_usd,
    headcount_latest,
    ltm_net_adds,
    ROUND(100.0 * ltm_net_adds / NULLIF(headcount_latest - ltm_net_adds, 0), 2)     AS ltm_headcount_growth_pct,
    ROUND(ltm_utilization_pct, 2)                                                   AS ltm_utilization_pct,
    ROUND(ltm_offshore_effort_pct, 2)                                               AS ltm_offshore_effort_pct,
    attrition_ltm_pct,
    ltm_quarters_with_data
FROM agg;

-- ---------------------------------------------------------------------
-- v_ltm_benchmark: the main scorecard (LTM vs peer median)
-- ---------------------------------------------------------------------
CREATE OR REPLACE VIEW v_ltm_benchmark AS
WITH m AS (
    SELECT
        (PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY ltm_op_margin_pct))::numeric        AS med_margin,
        (PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY ltm_rev_per_emp_usd))::numeric      AS med_rpe,
        (PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY ltm_utilization_pct))::numeric      AS med_util,
        (PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY attrition_ltm_pct))::numeric        AS med_attr,
        (PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY ltm_offshore_effort_pct))::numeric  AS med_offshore,
        (PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY ltm_rev_growth_pct))::numeric       AS med_growth,
        (PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY ltm_headcount_growth_pct))::numeric AS med_hc_growth
    FROM v_ltm
)
SELECT
    l.*,
    ROUND(m.med_margin, 2)                                       AS peer_med_op_margin_pct,
    ROUND(l.ltm_op_margin_pct - m.med_margin, 2)                 AS gap_op_margin_pp,
    ROUND(m.med_rpe, 0)                                          AS peer_med_rev_per_emp_usd,
    ROUND(100 * (l.ltm_rev_per_emp_usd / NULLIF(m.med_rpe, 0) - 1), 1) AS gap_rev_per_emp_pct,
    ROUND(l.ltm_utilization_pct - m.med_util, 2)                 AS gap_utilization_pp,
    ROUND(l.attrition_ltm_pct - m.med_attr, 2)                   AS gap_attrition_pp,
    ROUND(l.ltm_offshore_effort_pct - m.med_offshore, 2)         AS gap_offshore_pp,
    ROUND(l.ltm_rev_growth_pct - m.med_growth, 2)                AS gap_rev_growth_pp,
    ROUND(l.ltm_headcount_growth_pct - m.med_hc_growth, 2)       AS gap_headcount_growth_pp,
    RANK() OVER (ORDER BY l.ltm_op_margin_pct   DESC NULLS LAST) AS rank_op_margin,
    RANK() OVER (ORDER BY l.ltm_rev_per_emp_usd DESC NULLS LAST) AS rank_rev_per_emp,
    RANK() OVER (ORDER BY l.ltm_rev_growth_pct  DESC NULLS LAST) AS rank_growth
FROM v_ltm l
CROSS JOIN m;

-- ---------------------------------------------------------------------
-- v_mix_std: revenue mix in standard segments (via segment_map).
-- Anything not yet mapped shows as 'UNMAPPED: <name>', so fix segment_map.csv.
-- ---------------------------------------------------------------------
CREATE OR REPLACE VIEW v_mix_std AS
SELECT
    r.company_id,
    r.fy_quarter,
    r.dimension,
    COALESCE(s.segment_std, 'UNMAPPED: ' || r.segment_reported) AS segment_std,
    SUM(r.share_pct)                                            AS share_pct,
    ROUND(SUM(r.share_pct) / 100 * MAX(k.revenue_usd_mn), 2)    AS segment_revenue_usd_mn
FROM revenue_mix r
LEFT JOIN segment_map s
       ON s.company_id = r.company_id
      AND s.dimension  = r.dimension
      AND s.segment_reported = r.segment_reported
LEFT JOIN quarterly_kpi k
       ON k.company_id = r.company_id
      AND k.fy_quarter = r.fy_quarter
GROUP BY r.company_id, r.fy_quarter, r.dimension,
         COALESCE(s.segment_std, 'UNMAPPED: ' || r.segment_reported);

-- ---------------------------------------------------------------------
-- v_concentration: Herfindahl index of revenue mix.
-- HHI = sum of squared shares (0-1). Higher = more concentrated.
-- With ~8 verticals, about 0.125 = perfectly even; above 0.25 = concentrated.
-- ---------------------------------------------------------------------
CREATE OR REPLACE VIEW v_concentration AS
SELECT
    company_id,
    fy_quarter,
    dimension,
    ROUND(SUM(POWER(share_pct / 100, 2)), 3) AS hhi,
    MAX(share_pct)                           AS top_segment_share_pct,
    SUM(share_pct)                           AS total_share_pct   -- should be ~100
FROM v_mix_std
GROUP BY company_id, fy_quarter, dimension;
