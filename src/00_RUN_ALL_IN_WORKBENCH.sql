-- run the complete project in mysql workbench
-- project folder: D:/Egypt-Opportunity-Radar-Task3
-- open this file and execute the full script
-- local infile must be enabled in workbench and mysql server
-- target: mysql 5.7 or newer

/* ============================================================
   01 create schema
   ============================================================ */

-- check the connected mysql server version
SELECT VERSION() AS mysql_server_version;

-- create the project database
CREATE DATABASE IF NOT EXISTS egypt_opportunity_radar_v2
    CHARACTER SET utf8mb4
    COLLATE utf8mb4_unicode_ci;

USE egypt_opportunity_radar_v2;

-- create one row per industry
CREATE TABLE IF NOT EXISTS industries (
    isic4 CHAR(4) NOT NULL,
    isic4_name VARCHAR(200) NOT NULL,
    isic4_local_output_usd DECIMAL(24,4) NULL,
    isic4_imports_to_local_output_ratio DECIMAL(16,6) NULL,
    isic4_local_data_flag VARCHAR(40) NOT NULL,
    PRIMARY KEY (isic4)
) ENGINE=InnoDB;

-- create one row per product
CREATE TABLE IF NOT EXISTS products (
    hs6 CHAR(6) NOT NULL,
    hs_section VARCHAR(100) NOT NULL,
    description TEXT NOT NULL,
    analysis_scope VARCHAR(40) NOT NULL,
    imp_2022_usd DECIMAL(24,4) NOT NULL,
    imp_2023_usd DECIMAL(24,4) NOT NULL,
    imp_2024_usd DECIMAL(24,4) NOT NULL,
    imp_2025_usd DECIMAL(24,4) NOT NULL,
    exp_2022_usd DECIMAL(24,4) NOT NULL,
    exp_2023_usd DECIMAL(24,4) NOT NULL,
    exp_2024_usd DECIMAL(24,4) NOT NULL,
    exp_2025_usd DECIMAL(24,4) NOT NULL,
    imp_cagr_22_25_pct DECIMAL(14,4) NULL,
    export_import_ratio_2025 DECIMAL(14,6) NULL,
    bn_hs6_main_supplier VARCHAR(120) NULL,
    supplier_concentrated TINYINT(1) NOT NULL,
    isic4 CHAR(4) NULL,
    in_imc_guide TINYINT(1) NOT NULL,
    bn_hs6_supplier_share_pct DECIMAL(14,6) NULL,
    PRIMARY KEY (hs6),
    KEY idx_products_scope_imports (analysis_scope, imp_2025_usd),
    KEY idx_products_supplier_flag (supplier_concentrated),
    KEY idx_products_isic4 (isic4),
    CONSTRAINT fk_products_industry
        FOREIGN KEY (isic4) REFERENCES industries (isic4)
) ENGINE=InnoDB;

-- create one row per government sector
CREATE TABLE IF NOT EXISTS sectors (
    sector_name VARCHAR(180) NOT NULL,
    PRIMARY KEY (sector_name)
) ENGINE=InnoDB;

-- connect products to government sectors
CREATE TABLE IF NOT EXISTS sector_product_map (
    sector_name VARCHAR(180) NOT NULL,
    hs6_code CHAR(6) NOT NULL,
    PRIMARY KEY (sector_name, hs6_code),
    KEY idx_sector_product_hs6 (hs6_code),
    CONSTRAINT fk_sector_product_sector
        FOREIGN KEY (sector_name) REFERENCES sectors (sector_name),
    CONSTRAINT fk_sector_product_product
        FOREIGN KEY (hs6_code) REFERENCES products (hs6)
) ENGINE=InnoDB;

-- remove the retired shortlist view
DROP VIEW IF EXISTS v_rule_shortlist;
DROP VIEW IF EXISTS v_manufactured_products;
DROP VIEW IF EXISTS v_products_with_flags;

-- define approved scope and evidence flags
CREATE VIEW v_products_with_flags AS
SELECT
    p.*,
    i.isic4_name,
    i.isic4_local_output_usd,
    i.isic4_imports_to_local_output_ratio,
    i.isic4_local_data_flag,
    CASE
        WHEN p.analysis_scope = 'manufactured'
         AND p.hs6 NOT IN ('880510', '999999') THEN 1
        ELSE 0
    END AS in_scope,
    CASE
        WHEN i.isic4_local_data_flag = 'ok' THEN 1
        ELSE 0
    END AS local_gap_reliable,
    CASE
        WHEN EXISTS (
            SELECT 1
            FROM sector_product_map AS sm
            WHERE sm.hs6_code = p.hs6
        ) THEN 1
        ELSE 0
    END AS in_sector,
    p.in_imc_guide AS in_guide
FROM products AS p
LEFT JOIN industries AS i
    ON i.isic4 = p.isic4;

-- define the manufactured analysis population
CREATE VIEW v_manufactured_products AS
SELECT *
FROM v_products_with_flags
WHERE in_scope = 1;

-- scores and shortlist come from python
-- dynamic classes and scores are not stored here

/* ============================================================
   02 reload source csv files
   ============================================================ */

-- import source csv files into mysql workbench
-- project folder: D:/Egypt-Opportunity-Radar-Task3
-- local infile must be enabled on client and server

USE egypt_opportunity_radar_v2;

SHOW GLOBAL VARIABLES LIKE 'local_infile';
SHOW SESSION VARIABLES LIKE 'local_infile';

-- allow a complete repeatable data reload
SET SQL_SAFE_UPDATES = 0;

-- clear child rows before parent rows
DELETE FROM sector_product_map;
DELETE FROM products;
DELETE FROM sectors;
DELETE FROM industries;

SET SQL_SAFE_UPDATES = 1;

-- import industry records first
LOAD DATA LOCAL INFILE 'D:/Egypt-Opportunity-Radar-Task3/data/sql_ready/industries.csv'
INTO TABLE industries
CHARACTER SET utf8mb4
FIELDS TERMINATED BY ','
OPTIONALLY ENCLOSED BY '"'
ESCAPED BY '\\'
LINES TERMINATED BY '\n'
IGNORE 1 LINES;

-- import product records next
LOAD DATA LOCAL INFILE 'D:/Egypt-Opportunity-Radar-Task3/data/sql_ready/products.csv'
INTO TABLE products
CHARACTER SET utf8mb4
FIELDS TERMINATED BY ','
OPTIONALLY ENCLOSED BY '"'
ESCAPED BY '\\'
LINES TERMINATED BY '\n'
IGNORE 1 LINES;

-- import government sector names
LOAD DATA LOCAL INFILE 'D:/Egypt-Opportunity-Radar-Task3/data/sql_ready/sectors.csv'
INTO TABLE sectors
CHARACTER SET utf8mb4
FIELDS TERMINATED BY ','
OPTIONALLY ENCLOSED BY '"'
ESCAPED BY '\\'
LINES TERMINATED BY '\n'
IGNORE 1 LINES;

-- import unique sector product links
LOAD DATA LOCAL INFILE 'D:/Egypt-Opportunity-Radar-Task3/data/sql_ready/sector_product_map.csv'
INTO TABLE sector_product_map
CHARACTER SET utf8mb4
FIELDS TERMINATED BY ','
OPTIONALLY ENCLOSED BY '"'
ESCAPED BY '\\'
LINES TERMINATED BY '\n'
IGNORE 1 LINES;

-- remove windows carriage returns
SET SQL_SAFE_UPDATES = 0;
UPDATE industries
SET isic4_local_data_flag = TRIM(TRAILING '\r' FROM isic4_local_data_flag)
WHERE RIGHT(isic4_local_data_flag, 1) = CHAR(13);
UPDATE sectors
SET sector_name = TRIM(TRAILING '\r' FROM sector_name)
WHERE RIGHT(sector_name, 1) = CHAR(13);
UPDATE sector_product_map
SET hs6_code = TRIM(TRAILING '\r' FROM hs6_code)
WHERE RIGHT(hs6_code, 1) = CHAR(13);
SET SQL_SAFE_UPDATES = 1;

-- verify imported source row counts
SELECT COUNT(*) AS industries_rows FROM industries;
SELECT COUNT(*) AS products_rows FROM products;
SELECT COUNT(*) AS sectors_rows FROM sectors;
SELECT COUNT(*) AS sector_product_map_rows FROM sector_product_map;
SELECT COUNT(*) AS in_scope_manufactured_rows FROM v_manufactured_products;

-- run python before score analysis
-- python creates two shared score exports
-- sql analysis loads those exports as temporary tables

/* ============================================================
   03 load shared scores and run analysis
   ============================================================ */

-- run this analysis in mysql workbench
-- compatible with mysql 5.7 and newer
-- project folder: D:/Egypt-Opportunity-Radar-Task3
-- requires python score exports first
USE egypt_opportunity_radar_v2;

-- verify the connected mysql server version
SELECT VERSION() AS mysql_server_version;

-- set the reliable growth policy
SET @growth_import_2022_min_usd = 1000000;
SET @growth_import_2025_min_usd = 10000000;
SET @growth_periods = 3;

-- remove temporary analysis tables
DROP TEMPORARY TABLE IF EXISTS eor_product_scores;
DROP TEMPORARY TABLE IF EXISTS eor_score_weights;
DROP TEMPORARY TABLE IF EXISTS eor_rank_base;
DROP TEMPORARY TABLE IF EXISTS eor_rank_position_lookup;
DROP TEMPORARY TABLE IF EXISTS eor_rank_share_lookup;
DROP TEMPORARY TABLE IF EXISTS eor_rank_totals;
DROP TEMPORARY TABLE IF EXISTS eor_ranked_products;
DROP TEMPORARY TABLE IF EXISTS eor_class_rank_base;
DROP TEMPORARY TABLE IF EXISTS eor_class_rank_position_lookup;
DROP TEMPORARY TABLE IF EXISTS eor_class_rank_share_lookup;
DROP TEMPORARY TABLE IF EXISTS eor_class_totals;
DROP TEMPORARY TABLE IF EXISTS eor_class_ranked_products;
DROP TEMPORARY TABLE IF EXISTS eor_distinct_industries_by_class;

-- store one shared score row per product
CREATE TEMPORARY TABLE eor_product_scores (
    hs6 CHAR(6) NOT NULL PRIMARY KEY,
    size_tier VARCHAR(8) NOT NULL,
    avg_imports_4y_usd DECIMAL(24,6) NOT NULL,
    avg_exports_4y_usd DECIMAL(24,6) NOT NULL,
    import_substitution_score DECIMAL(12,8) NOT NULL,
    import_substitution_rank INT NOT NULL,
    export_capability_score DECIMAL(12,8) NOT NULL,
    export_capability_rank INT NOT NULL,
    evidence_confidence_score DECIMAL(12,8) NOT NULL,
    import_score_percentile_rank DECIMAL(12,8) NOT NULL,
    export_score_percentile_rank DECIMAL(12,8) NOT NULL,
    import_substitution_cutoff DECIMAL(12,8) NOT NULL,
    export_capability_cutoff DECIMAL(12,8) NOT NULL,
    import_score_priority TINYINT(1) NOT NULL,
    export_score_priority TINYINT(1) NOT NULL,
    candidate TINYINT(1) NOT NULL,
    shortlist_type VARCHAR(40) NOT NULL,
    supplier_share_for_score DECIMAL(14,6) NULL,
    supplier_share_imputed TINYINT(1) NOT NULL,
    supplier_share_unavailable TINYINT(1) NOT NULL,
    supplier_share_imputation_source VARCHAR(60) NULL,
    imp_growth_metric_pct DECIMAL(18,8) NULL,
    imp_growth_method VARCHAR(30) NULL,
    exp_growth_metric_pct DECIMAL(18,8) NULL,
    exp_growth_method VARCHAR(30) NULL,
    import_growth_not_calculable TINYINT(1) NOT NULL,
    export_growth_not_calculable TINYINT(1) NOT NULL,
    export_position_not_calculable TINYINT(1) NOT NULL,
    local_output_missing TINYINT(1) NOT NULL,
    local_ratio_missing TINYINT(1) NOT NULL
) ENGINE=InnoDB;

-- load score results created by python
LOAD DATA LOCAL INFILE 'D:/Egypt-Opportunity-Radar-Task3/data/sql_ready/analysis_product_scores.csv'
INTO TABLE eor_product_scores
CHARACTER SET utf8mb4
FIELDS TERMINATED BY ','
OPTIONALLY ENCLOSED BY '"'
ESCAPED BY '\\'
LINES TERMINATED BY '\n'
IGNORE 1 LINES
(
    hs6, size_tier, avg_imports_4y_usd, avg_exports_4y_usd,
    import_substitution_score, import_substitution_rank,
    export_capability_score, export_capability_rank,
    evidence_confidence_score, import_score_percentile_rank,
    export_score_percentile_rank, import_substitution_cutoff,
    export_capability_cutoff, import_score_priority,
    export_score_priority, candidate, shortlist_type,
    @supplier_share_for_score, supplier_share_imputed,
    supplier_share_unavailable, @supplier_share_imputation_source,
    @imp_growth_metric_pct, @imp_growth_method,
    @exp_growth_metric_pct, @exp_growth_method,
    import_growth_not_calculable, export_growth_not_calculable,
    export_position_not_calculable, local_output_missing,
    local_ratio_missing
)
SET
    supplier_share_for_score = NULLIF(@supplier_share_for_score, ''),
    supplier_share_imputation_source = NULLIF(@supplier_share_imputation_source, ''),
    imp_growth_metric_pct = NULLIF(@imp_growth_metric_pct, ''),
    imp_growth_method = NULLIF(@imp_growth_method, ''),
    exp_growth_metric_pct = NULLIF(@exp_growth_metric_pct, ''),
    exp_growth_method = NULLIF(@exp_growth_method, '');

-- store the exact weights used by python
CREATE TEMPORARY TABLE eor_score_weights (
    score_model VARCHAR(40) NOT NULL,
    component VARCHAR(80) NOT NULL,
    weight_pct DECIMAL(12,8) NOT NULL,
    PRIMARY KEY (score_model, component)
) ENGINE=InnoDB;

-- load the model weight audit
LOAD DATA LOCAL INFILE 'D:/Egypt-Opportunity-Radar-Task3/data/sql_ready/score_model_weights.csv'
INTO TABLE eor_score_weights
CHARACTER SET utf8mb4
FIELDS TERMINATED BY ','
OPTIONALLY ENCLOSED BY '"'
ESCAPED BY '\\'
LINES TERMINATED BY '\n'
IGNORE 1 LINES;

/* section one: verify shared model outputs */

-- check source and score row counts
SELECT
    (SELECT COUNT(*) FROM v_manufactured_products) AS source_products,
    COUNT(*) AS scored_products,
    COUNT(DISTINCT hs6) AS unique_scored_products
FROM eor_product_scores;

-- summarize dynamic classes from python
SELECT size_tier, COUNT(*) AS products,
       SUM(avg_imports_4y_usd) AS average_imports_total_usd
FROM eor_product_scores
GROUP BY size_tier
ORDER BY FIELD(size_tier, 'Big', 'Mid', 'Small');

-- validate the shared model weights
SELECT score_model, SUM(weight_pct) AS total_weight_pct
FROM eor_score_weights
GROUP BY score_model
ORDER BY score_model;

-- validate score priorities against cutoffs
SELECT
    SUM(import_score_priority <> (import_substitution_score >= import_substitution_cutoff)) AS import_flag_mismatches,
    SUM(export_score_priority <> (export_capability_score >= export_capability_cutoff)) AS export_flag_mismatches,
    SUM(candidate <> (import_score_priority OR export_score_priority)) AS shortlist_flag_mismatches
FROM eor_product_scores;

-- show the complete score weight audit
SELECT score_model, component, weight_pct
FROM eor_score_weights
ORDER BY score_model, weight_pct DESC;

/* section two: the trade picture */

-- q1 compare manufactured trade by year
SELECT 2022 AS year,
       SUM(imp_2022_usd) AS imports_usd,
       SUM(exp_2022_usd) AS exports_usd,
       SUM(imp_2022_usd) - SUM(exp_2022_usd) AS trade_gap_usd
FROM v_manufactured_products
UNION ALL
SELECT 2023, SUM(imp_2023_usd), SUM(exp_2023_usd), SUM(imp_2023_usd) - SUM(exp_2023_usd)
FROM v_manufactured_products
UNION ALL
SELECT 2024, SUM(imp_2024_usd), SUM(exp_2024_usd), SUM(imp_2024_usd) - SUM(exp_2024_usd)
FROM v_manufactured_products
UNION ALL
SELECT 2025, SUM(imp_2025_usd), SUM(exp_2025_usd), SUM(imp_2025_usd) - SUM(exp_2025_usd)
FROM v_manufactured_products;

-- q2 prepare ranking source copies
DROP TEMPORARY TABLE IF EXISTS eor_rank_base;
DROP TEMPORARY TABLE IF EXISTS eor_rank_position_lookup;
DROP TEMPORARY TABLE IF EXISTS eor_rank_share_lookup;
DROP TEMPORARY TABLE IF EXISTS eor_rank_totals;
DROP TEMPORARY TABLE IF EXISTS eor_ranked_products;

CREATE TEMPORARY TABLE eor_rank_base AS
SELECT hs6, avg_imports_4y_usd
FROM eor_product_scores;

CREATE TEMPORARY TABLE eor_rank_position_lookup AS
SELECT hs6, avg_imports_4y_usd
FROM eor_product_scores;

CREATE TEMPORARY TABLE eor_rank_share_lookup AS
SELECT hs6, avg_imports_4y_usd
FROM eor_product_scores;

CREATE TEMPORARY TABLE eor_rank_totals AS
SELECT SUM(avg_imports_4y_usd) AS total_imports
FROM eor_product_scores;

CREATE TEMPORARY TABLE eor_ranked_products AS
SELECT current_product.hs6,
       current_product.avg_imports_4y_usd,
       (
           SELECT COUNT(*)
           FROM eor_rank_position_lookup AS other_product
           WHERE other_product.avg_imports_4y_usd > current_product.avg_imports_4y_usd
              OR (
                  other_product.avg_imports_4y_usd = current_product.avg_imports_4y_usd
                  AND other_product.hs6 <= current_product.hs6
              )
       ) AS product_position,
       (
           SELECT SUM(previous_products.avg_imports_4y_usd)
           FROM eor_rank_share_lookup AS previous_products
           WHERE previous_products.avg_imports_4y_usd > current_product.avg_imports_4y_usd
              OR (
                  previous_products.avg_imports_4y_usd = current_product.avg_imports_4y_usd
                  AND previous_products.hs6 <= current_product.hs6
              )
       ) / totals.total_imports AS cumulative_share
FROM eor_rank_base AS current_product
CROSS JOIN eor_rank_totals AS totals;

-- q2 summarize overall import concentration
SELECT COUNT(*) AS manufactured_products,
       MIN(CASE WHEN cumulative_share >= 0.50 THEN product_position END) AS products_to_50_pct,
       MIN(CASE WHEN cumulative_share >= 0.80 THEN product_position END) AS products_to_80_pct,
       MAX(CASE WHEN product_position = 100 THEN cumulative_share END) * 100 AS top_100_share_pct
FROM eor_ranked_products;

-- q2 prepare class ranking source copies
CREATE TEMPORARY TABLE eor_class_rank_base AS
SELECT size_tier, hs6, avg_imports_4y_usd
FROM eor_product_scores;

CREATE TEMPORARY TABLE eor_class_rank_position_lookup AS
SELECT size_tier, hs6, avg_imports_4y_usd
FROM eor_product_scores;

CREATE TEMPORARY TABLE eor_class_rank_share_lookup AS
SELECT size_tier, hs6, avg_imports_4y_usd
FROM eor_product_scores;

CREATE TEMPORARY TABLE eor_class_totals AS
SELECT size_tier, SUM(avg_imports_4y_usd) AS total_imports
FROM eor_product_scores
GROUP BY size_tier;

-- q2 rank products within each class
CREATE TEMPORARY TABLE eor_class_ranked_products AS
SELECT current_product.size_tier,
       current_product.hs6,
       current_product.avg_imports_4y_usd,
       (
           SELECT COUNT(*)
           FROM eor_class_rank_position_lookup AS other_product
           WHERE other_product.size_tier = current_product.size_tier
             AND (
                 other_product.avg_imports_4y_usd > current_product.avg_imports_4y_usd
                 OR (
                     other_product.avg_imports_4y_usd = current_product.avg_imports_4y_usd
                     AND other_product.hs6 <= current_product.hs6
                 )
             )
       ) AS product_position,
       (
           SELECT SUM(previous_products.avg_imports_4y_usd)
           FROM eor_class_rank_share_lookup AS previous_products
           WHERE previous_products.size_tier = current_product.size_tier
             AND (
                 previous_products.avg_imports_4y_usd > current_product.avg_imports_4y_usd
                 OR (
                     previous_products.avg_imports_4y_usd = current_product.avg_imports_4y_usd
                     AND previous_products.hs6 <= current_product.hs6
                 )
             )
       ) / class_totals.total_imports AS cumulative_share
FROM eor_class_rank_base AS current_product
JOIN eor_class_totals AS class_totals
    ON class_totals.size_tier = current_product.size_tier;

-- q2 compare concentration within classes
SELECT size_tier,
       COUNT(*) AS products_in_class,
       MIN(CASE WHEN cumulative_share >= 0.50 THEN product_position END) AS products_to_50_pct,
       MIN(CASE WHEN cumulative_share >= 0.80 THEN product_position END) AS products_to_80_pct
FROM eor_class_ranked_products
GROUP BY size_tier
ORDER BY FIELD(size_tier, 'Big', 'Mid', 'Small');

-- q3 rank product family trade gaps
SELECT s.size_tier, p.hs_section,
       SUM(p.imp_2025_usd) AS imports_2025_usd,
       SUM(p.exp_2025_usd) AS exports_2025_usd,
       SUM(p.imp_2025_usd) - SUM(p.exp_2025_usd) AS deficit_2025_usd
FROM v_manufactured_products AS p
JOIN eor_product_scores AS s ON s.hs6 = p.hs6
GROUP BY s.size_tier, p.hs_section
ORDER BY FIELD(s.size_tier, 'Big', 'Mid', 'Small'), deficit_2025_usd DESC;

-- q4 summarize cagr and proxy separately
SELECT s.size_tier,
       SUM(p.imp_2022_usd > 0) AS cagr_products,
       SUM(s.imp_growth_method = 'zero_base_proxy') AS zero_base_proxy_products,
       SUM(s.import_growth_not_calculable) AS not_calculable_products,
       AVG(CASE WHEN p.imp_2022_usd > 0 THEN
           (POWER(p.imp_2025_usd * 1.0 / p.imp_2022_usd, 1.0 / @growth_periods) - 1.0) * 100.0
           ELSE NULL END) AS average_cagr_pct,
       SUM(p.imp_2022_usd >= @growth_import_2022_min_usd
           AND p.imp_2025_usd >= @growth_import_2025_min_usd) AS reliable_growth_products
FROM eor_product_scores AS s
JOIN v_manufactured_products AS p ON p.hs6 = s.hs6
GROUP BY s.size_tier
ORDER BY FIELD(s.size_tier, 'Big', 'Mid', 'Small');

-- q4 rank the five reliable import growers
SELECT p.hs6, p.description, s.size_tier,
       p.imp_2022_usd, p.imp_2025_usd,
       (POWER(p.imp_2025_usd * 1.0 / p.imp_2022_usd, 1.0 / @growth_periods) - 1.0) * 100.0 AS import_cagr_pct
FROM v_manufactured_products AS p
JOIN eor_product_scores AS s ON s.hs6 = p.hs6
WHERE p.imp_2022_usd >= @growth_import_2022_min_usd
  AND p.imp_2025_usd >= @growth_import_2025_min_usd
  AND p.imp_2022_usd > 0
ORDER BY import_cagr_pct DESC, p.hs6
LIMIT 5;

-- q5 estimate supplier exposure by class
SELECT s.size_tier,
       COALESCE(p.bn_hs6_main_supplier, 'Unknown supplier') AS supplier_country,
       COUNT(*) AS products,
       SUM(s.supplier_share_imputed) AS products_with_imputed_share,
       SUM(s.supplier_share_unavailable) AS products_without_share,
       SUM(CASE WHEN s.supplier_share_for_score IS NOT NULL
                THEN p.imp_2025_usd * s.supplier_share_for_score / 100.0 ELSE 0 END) AS estimated_exposure_2025_usd
FROM v_manufactured_products AS p
JOIN eor_product_scores AS s ON s.hs6 = p.hs6
GROUP BY s.size_tier, COALESCE(p.bn_hs6_main_supplier, 'Unknown supplier')
ORDER BY FIELD(s.size_tier, 'Big', 'Mid', 'Small'), estimated_exposure_2025_usd DESC;

/* section three: local production and official coverage */

-- q6 keep one industry per class
DROP TEMPORARY TABLE IF EXISTS eor_distinct_industries_by_class;
CREATE TEMPORARY TABLE eor_distinct_industries_by_class AS
SELECT DISTINCT s.size_tier,
       i.isic4,
       i.isic4_name,
       i.isic4_local_output_usd,
       i.isic4_imports_to_local_output_ratio,
       i.isic4_local_data_flag
FROM eor_product_scores AS s
JOIN v_manufactured_products AS p ON p.hs6 = s.hs6
JOIN industries AS i ON i.isic4 = p.isic4;

-- q6 summarize distinct linked industries
SELECT size_tier,
       COUNT(DISTINCT isic4) AS linked_industries,
       SUM(isic4_local_data_flag = 'ok') AS industries_with_reliable_data,
       SUM(isic4_local_data_flag = 'ok' AND isic4_imports_to_local_output_ratio > 1) AS imports_above_local_output,
       AVG(isic4_local_output_usd) AS average_distinct_industry_output_usd
FROM eor_distinct_industries_by_class
GROUP BY size_tier
ORDER BY FIELD(size_tier, 'Big', 'Mid', 'Small');

-- q6 rank the strongest distinct industries
SELECT isic4, isic4_name,
       isic4_imports_to_local_output_ratio,
       isic4_local_output_usd
FROM (
    SELECT DISTINCT isic4, isic4_name,
           isic4_imports_to_local_output_ratio,
           isic4_local_output_usd
    FROM industries AS i
    JOIN v_manufactured_products AS p ON p.isic4 = i.isic4
    WHERE i.isic4_local_data_flag = 'ok'
      AND i.isic4_imports_to_local_output_ratio IS NOT NULL
) AS distinct_industries
ORDER BY isic4_imports_to_local_output_ratio DESC, isic4
LIMIT 8;

-- q7 measure overall official coverage
SELECT COUNT(*) AS manufactured_products,
       SUM(EXISTS (
           SELECT 1 FROM sector_product_map AS sm WHERE sm.hs6_code = p.hs6
       )) AS government_covered_products,
       SUM(p.in_guide) AS imc_covered_products,
       SUM(p.in_guide OR EXISTS (
           SELECT 1 FROM sector_product_map AS sm WHERE sm.hs6_code = p.hs6
       )) AS products_in_either_list,
       SUM(CASE WHEN EXISTS (
           SELECT 1 FROM sector_product_map AS sm WHERE sm.hs6_code = p.hs6
       ) THEN p.imp_2025_usd ELSE 0 END) * 100.0 / SUM(p.imp_2025_usd) AS government_import_share_pct,
       SUM(CASE WHEN p.in_guide = 1 THEN p.imp_2025_usd ELSE 0 END) * 100.0 / SUM(p.imp_2025_usd) AS imc_import_share_pct,
       SUM(CASE WHEN p.in_guide = 1 OR EXISTS (
           SELECT 1 FROM sector_product_map AS sm WHERE sm.hs6_code = p.hs6
       ) THEN p.imp_2025_usd ELSE 0 END) * 100.0 / SUM(p.imp_2025_usd) AS either_import_share_pct
FROM v_manufactured_products AS p;

-- q7 compare official coverage within classes
SELECT s.size_tier,
       COUNT(*) AS products,
       SUM(CASE WHEN EXISTS (
           SELECT 1 FROM sector_product_map AS sm WHERE sm.hs6_code = p.hs6
       ) THEN p.imp_2025_usd ELSE 0 END) * 100.0 / SUM(p.imp_2025_usd) AS government_share_pct,
       SUM(CASE WHEN p.in_guide = 1 THEN p.imp_2025_usd ELSE 0 END) * 100.0 / SUM(p.imp_2025_usd) AS imc_share_pct,
       SUM(CASE WHEN p.in_guide = 1 OR EXISTS (
           SELECT 1 FROM sector_product_map AS sm WHERE sm.hs6_code = p.hs6
       ) THEN p.imp_2025_usd ELSE 0 END) * 100.0 / SUM(p.imp_2025_usd) AS either_share_pct
FROM v_manufactured_products AS p
JOIN eor_product_scores AS s ON s.hs6 = p.hs6
GROUP BY s.size_tier
ORDER BY FIELD(s.size_tier, 'Big', 'Mid', 'Small');

-- q7 list government sector memberships
SELECT sm.sector_name,
       COUNT(DISTINCT p.hs6) AS unique_products_in_sector,
       SUM(p.imp_2025_usd) AS linked_imports_2025_usd
FROM sector_product_map AS sm
JOIN v_manufactured_products AS p ON p.hs6 = sm.hs6_code
GROUP BY sm.sector_name
ORDER BY linked_imports_2025_usd DESC
LIMIT 10;

/* section four: shared score priorities */

-- q8 summarize score priorities by class
SELECT size_tier, COUNT(*) AS shortlisted_products,
       SUM(import_score_priority) AS import_priorities,
       SUM(export_score_priority) AS export_priorities,
       SUM(import_score_priority AND export_score_priority) AS both_priorities,
       AVG(import_substitution_score) AS average_import_score,
       AVG(export_capability_score) AS average_export_score,
       AVG(evidence_confidence_score) AS average_evidence_confidence
FROM eor_product_scores
WHERE candidate = 1
GROUP BY size_tier
ORDER BY FIELD(size_tier, 'Big', 'Mid', 'Small');

-- q8 show import substitution priorities
SELECT hs6, size_tier, import_substitution_score, import_substitution_rank,
       export_capability_score, evidence_confidence_score, shortlist_type
FROM eor_product_scores
WHERE import_score_priority = 1
ORDER BY FIELD(size_tier, 'Big', 'Mid', 'Small'), import_substitution_score DESC;

-- q8 show export capability priorities
SELECT hs6, size_tier, export_capability_score, export_capability_rank,
       import_substitution_score, evidence_confidence_score, shortlist_type
FROM eor_product_scores
WHERE export_score_priority = 1
ORDER BY FIELD(size_tier, 'Big', 'Mid', 'Small'), export_capability_score DESC;

-- q9 review local evidence for priorities
SELECT classes.size_tier,
       statuses.local_evidence_status,
       COALESCE(summary.products, 0) AS products,
       COALESCE(summary.imports_2025_usd, 0) AS imports_2025_usd,
       summary.average_import_score,
       summary.average_export_score,
       summary.average_evidence_confidence
FROM (
    SELECT 'Big' AS size_tier
    UNION ALL SELECT 'Mid'
    UNION ALL SELECT 'Small'
) AS classes
CROSS JOIN (
    SELECT 1 AS local_gap_reliable, 'reliable industry data' AS local_evidence_status
    UNION ALL
    SELECT 0, 'limited or missing industry data'
) AS statuses
LEFT JOIN (
    SELECT s.size_tier,
           p.local_gap_reliable,
           COUNT(DISTINCT s.hs6) AS products,
           SUM(p.imp_2025_usd) AS imports_2025_usd,
           AVG(s.import_substitution_score) AS average_import_score,
           AVG(s.export_capability_score) AS average_export_score,
           AVG(s.evidence_confidence_score) AS average_evidence_confidence
    FROM eor_product_scores AS s
    JOIN v_manufactured_products AS p ON p.hs6 = s.hs6
    WHERE s.candidate = 1
    GROUP BY s.size_tier, p.local_gap_reliable
) AS summary
    ON summary.size_tier = classes.size_tier
   AND summary.local_gap_reliable = statuses.local_gap_reliable
ORDER BY FIELD(classes.size_tier, 'Big', 'Mid', 'Small'),
         statuses.local_gap_reliable DESC;

-- q9 show priority products with weak local evidence
SELECT s.hs6, p.description, s.size_tier,
       s.import_substitution_score, s.export_capability_score,
       s.evidence_confidence_score, p.isic4, p.isic4_local_data_flag
FROM eor_product_scores AS s
JOIN v_manufactured_products AS p ON p.hs6 = s.hs6
WHERE s.candidate = 1 AND p.local_gap_reliable = 0
ORDER BY FIELD(s.size_tier, 'Big', 'Mid', 'Small'),
         s.import_substitution_score DESC;

-- q10 summarize priorities outside official lists
SELECT classes.size_tier,
       COALESCE(summary.uncovered_priorities, 0) AS uncovered_priorities,
       COALESCE(summary.imports_2025_usd, 0) AS imports_2025_usd,
       summary.average_import_score,
       summary.average_export_score,
       summary.average_evidence_confidence
FROM (
    SELECT 'Big' AS size_tier
    UNION ALL SELECT 'Mid'
    UNION ALL SELECT 'Small'
) AS classes
LEFT JOIN (
    SELECT s.size_tier,
           COUNT(DISTINCT s.hs6) AS uncovered_priorities,
           SUM(p.imp_2025_usd) AS imports_2025_usd,
           AVG(s.import_substitution_score) AS average_import_score,
           AVG(s.export_capability_score) AS average_export_score,
           AVG(s.evidence_confidence_score) AS average_evidence_confidence
    FROM eor_product_scores AS s
    JOIN v_manufactured_products AS p ON p.hs6 = s.hs6
    WHERE s.candidate = 1 AND p.in_sector = 0 AND p.in_guide = 0
    GROUP BY s.size_tier
) AS summary ON summary.size_tier = classes.size_tier
ORDER BY FIELD(classes.size_tier, 'Big', 'Mid', 'Small');

-- q10 show the highest ranked uncovered priorities
SELECT s.hs6, p.description, s.size_tier, s.shortlist_type,
       s.import_substitution_score, s.export_capability_score,
       s.evidence_confidence_score
FROM eor_product_scores AS s
JOIN v_manufactured_products AS p ON p.hs6 = s.hs6
WHERE s.candidate = 1 AND p.in_sector = 0 AND p.in_guide = 0
ORDER BY GREATEST(s.import_substitution_score, s.export_capability_score) DESC, s.hs6
LIMIT 10;

/* section five: final consistency checks */

-- check shortlist and score integrity
SELECT
    COUNT(*) AS scored_products,
    SUM(candidate = 1) AS shortlisted_products,
    COUNT(DISTINCT hs6) AS unique_hs6,
    SUM(candidate <> (import_score_priority OR export_score_priority)) AS shortlist_flag_errors,
    SUM(import_substitution_score NOT BETWEEN 0 AND 100
        OR export_capability_score NOT BETWEEN 0 AND 100
        OR evidence_confidence_score NOT BETWEEN 0 AND 100) AS out_of_range_scores
FROM eor_product_scores;

-- show the products outside both official lists
SELECT s.hs6, s.size_tier, s.shortlist_type,
       s.import_substitution_score, s.export_capability_score,
       s.evidence_confidence_score
FROM eor_product_scores AS s
JOIN v_manufactured_products AS p ON p.hs6 = s.hs6
WHERE s.candidate = 1 AND p.in_sector = 0 AND p.in_guide = 0
ORDER BY FIELD(s.size_tier, 'Big', 'Mid', 'Small'),
         GREATEST(s.import_substitution_score, s.export_capability_score) DESC;
