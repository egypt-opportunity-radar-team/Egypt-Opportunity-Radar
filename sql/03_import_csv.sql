-- update this folder path once if the project is stored elsewhere
-- local_infile must be enabled on the client and server
USE egypt_opportunity_radar_v2;

SHOW GLOBAL VARIABLES LIKE 'local_infile';
SHOW SESSION VARIABLES LIKE 'local_infile';
SET SQL_SAFE_UPDATES = 0;
DELETE FROM sector_product_map;
DELETE FROM products;
DELETE FROM sectors;
DELETE FROM industries;
SET SQL_SAFE_UPDATES = 1;

LOAD DATA LOCAL INFILE 'd:/cleaning(3)/FINAL/Afinal/data/scores data/industries.csv'
INTO TABLE industries
CHARACTER SET utf8mb4
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"' ESCAPED BY '\\'
LINES TERMINATED BY '\n' IGNORE 1 LINES
(isic4, isic4_name, @local_out, @ratio, isic4_local_data_flag)
SET isic4_local_output_usd = NULLIF(@local_out, ''),
    isic4_imports_to_local_output_ratio = NULLIF(@ratio, '');

LOAD DATA LOCAL INFILE 'd:/cleaning(3)/FINAL/Afinal/data/scores data/products.csv'
INTO TABLE products
CHARACTER SET utf8mb4
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"' ESCAPED BY '\\'
LINES TERMINATED BY '\n' IGNORE 1 LINES
(
    hs6, hs_section, description, analysis_scope,
    imp_2022_usd, imp_2023_usd, imp_2024_usd, imp_2025_usd,
    exp_2022_usd, exp_2023_usd, exp_2024_usd, exp_2025_usd,
    @imp_change, @imp_cagr, @exp_cagr, @ratio_2025, @ratio_4y,
    @avg_imports, @avg_exports, @size_tier, @main_supplier,
    supplier_concentrated, @isic4, in_imc_guide, @supplier_share
)
SET imp_change_22_25_pct = NULLIF(@imp_change, ''),
    imp_cagr_22_25_pct = NULLIF(@imp_cagr, ''),
    exp_cagr_22_25_pct = NULLIF(@exp_cagr, ''),
    export_import_ratio_2025 = NULLIF(@ratio_2025, ''),
    export_import_ratio_4y = NULLIF(@ratio_4y, ''),
    avg_imports_4y_usd = NULLIF(@avg_imports, ''),
    avg_exports_4y_usd = NULLIF(@avg_exports, ''),
    size_tier = NULLIF(@size_tier, ''),
    bn_hs6_main_supplier = NULLIF(@main_supplier, ''),
    isic4 = NULLIF(@isic4, ''),
    bn_hs6_supplier_share_pct = NULLIF(@supplier_share, '');

LOAD DATA LOCAL INFILE 'd:/cleaning(3)/FINAL/Afinal/data/scores data/sectors.csv'
INTO TABLE sectors
CHARACTER SET utf8mb4
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"' ESCAPED BY '\\'
LINES TERMINATED BY '\n' IGNORE 1 LINES
(sector_name);

LOAD DATA LOCAL INFILE 'd:/cleaning(3)/FINAL/Afinal/data/scores data/sector_product_map.csv'
INTO TABLE sector_product_map
CHARACTER SET utf8mb4
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"' ESCAPED BY '\\'
LINES TERMINATED BY '\n' IGNORE 1 LINES
(sector_name, hs6_code);

SET SQL_SAFE_UPDATES = 0;
UPDATE industries SET isic4_local_data_flag = TRIM(TRAILING '\r' FROM isic4_local_data_flag)
WHERE RIGHT(isic4_local_data_flag, 1) = CHAR(13);
UPDATE sectors SET sector_name = TRIM(TRAILING '\r' FROM sector_name)
WHERE RIGHT(sector_name, 1) = CHAR(13);
UPDATE sector_product_map SET hs6_code = TRIM(TRAILING '\r' FROM hs6_code)
WHERE RIGHT(hs6_code, 1) = CHAR(13);
SET SQL_SAFE_UPDATES = 1;

SELECT COUNT(*) AS industries_rows FROM industries;
SELECT COUNT(*) AS products_rows FROM products;
SELECT COUNT(*) AS sectors_rows FROM sectors;
SELECT COUNT(*) AS sector_product_map_rows FROM sector_product_map;
SELECT COUNT(*) AS manufactured_rows FROM v_manufactured_products;
SELECT size_tier, COUNT(*) AS products FROM v_manufactured_products GROUP BY size_tier;

-- run the Python notebook first; analysis_product_scores.csv is the shared score input
