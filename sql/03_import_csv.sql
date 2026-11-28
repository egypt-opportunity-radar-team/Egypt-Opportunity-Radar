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
