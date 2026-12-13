-- =====================================================================
-- 01_schema_and_load.sql: Indian IT Vendor Benchmarking (PostgreSQL)
--
-- HOW TO RUN (Windows):
--   1. Install PostgreSQL (it includes pgAdmin and "SQL Shell (psql)").
--   2. Open "SQL Shell (psql)", log in, then:
--        CREATE DATABASE vendor_bench;
--        \c vendor_bench
--   3. Change the folder in \set below to where your data/ folder is.
--      Use FORWARD slashes, e.g. C:/Users/you/Documents/vendor-benchmarking/data
--   4. Run this file:   \i 'C:/Users/you/Documents/vendor-benchmarking/sql/01_schema_and_load.sql'
--      Then:            \i 'C:/Users/you/Documents/vendor-benchmarking/sql/02_views.sql'
--      Run 03_analysis.sql queries one at a time (pgAdmin's Query Tool is
--      easiest for reading results). 02 and 03 are plain SQL and also run in
--      pgAdmin. Only this file needs psql, because of \copy.
--
-- Re-running is safe: tables are dropped and reloaded from the CSVs,
-- so after you add data to the CSVs, just run 01 and 02 again.
-- =====================================================================

\set datadir 'C:/CHANGE/ME/vendor-benchmarking/data'

DROP VIEW  IF EXISTS v_concentration, v_mix_std, v_ltm_benchmark, v_ltm,
                     v_benchmark, v_peer_median, v_kpi CASCADE;
DROP TABLE IF EXISTS revenue_mix, segment_map, quarterly_kpi, quarter, company CASCADE;

CREATE TABLE company (
    company_id    TEXT PRIMARY KEY,
    company_name  TEXT NOT NULL,
    ir_page_hint  TEXT
);

CREATE TABLE quarter (
    fy_quarter     TEXT PRIMARY KEY,          -- e.g. Q2FY27
    fiscal_year    INT  NOT NULL,
    q              INT  NOT NULL CHECK (q BETWEEN 1 AND 4),
    quarter_start  DATE NOT NULL,
    quarter_end    DATE NOT NULL,
    seq            INT  NOT NULL UNIQUE       -- 1 = oldest; used for ordering / lags
);

CREATE TABLE quarterly_kpi (
    company_id           TEXT REFERENCES company(company_id),
    fy_quarter           TEXT REFERENCES quarter(fy_quarter),
    revenue_usd_mn       NUMERIC(12,2) CHECK (revenue_usd_mn > 0),
    op_margin_pct        NUMERIC(5,2)  CHECK (op_margin_pct BETWEEN -50 AND 60),
    headcount            INT           CHECK (headcount > 0),
    attrition_ltm_pct    NUMERIC(5,2)  CHECK (attrition_ltm_pct BETWEEN 0 AND 60),
    utilization_pct      NUMERIC(5,2)  CHECK (utilization_pct BETWEEN 40 AND 100),
    offshore_effort_pct  NUMERIC(5,2)  CHECK (offshore_effort_pct BETWEEN 0 AND 100),
    source               TEXT,
    notes                TEXT,
    PRIMARY KEY (company_id, fy_quarter)
);

CREATE TABLE revenue_mix (
    company_id        TEXT REFERENCES company(company_id),
    fy_quarter        TEXT REFERENCES quarter(fy_quarter),
    dimension         TEXT CHECK (dimension IN ('vertical','geography','service_line')),
    segment_reported  TEXT,
    share_pct         NUMERIC(5,2) CHECK (share_pct BETWEEN 0 AND 100),
    PRIMARY KEY (company_id, fy_quarter, dimension, segment_reported)
);

-- Normalisation layer: each vendor's own segment names -> one standard list
CREATE TABLE segment_map (
    company_id        TEXT REFERENCES company(company_id),
    dimension         TEXT CHECK (dimension IN ('vertical','geography','service_line')),
    segment_reported  TEXT,
    segment_std       TEXT NOT NULL,
    PRIMARY KEY (company_id, dimension, segment_reported)
);

-- ---------- Load CSVs (psql \copy reads files from YOUR machine) ----------
-- Empty cells load as NULL, which is what we want for undisclosed metrics.
-- \copy doesn't expand psql variables, so we change into the data folder
-- first and use relative file names.
\cd :'datadir'
\copy company       FROM 'companies.csv'      WITH (FORMAT csv, HEADER true)
\copy quarter       FROM 'quarters.csv'       WITH (FORMAT csv, HEADER true)
\copy quarterly_kpi FROM 'quarterly_kpis.csv' WITH (FORMAT csv, HEADER true)
\copy segment_map   FROM 'segment_map.csv'    WITH (FORMAT csv, HEADER true)
\copy revenue_mix   FROM 'revenue_mix.csv'    WITH (FORMAT csv, HEADER true)

-- Quick check
SELECT 'company' AS tbl, COUNT(*) FROM company
UNION ALL SELECT 'quarter', COUNT(*) FROM quarter
UNION ALL SELECT 'quarterly_kpi', COUNT(*) FROM quarterly_kpi
UNION ALL SELECT 'revenue_mix', COUNT(*) FROM revenue_mix
UNION ALL SELECT 'segment_map', COUNT(*) FROM segment_map;
