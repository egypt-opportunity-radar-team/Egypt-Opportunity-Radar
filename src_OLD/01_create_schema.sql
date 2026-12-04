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
