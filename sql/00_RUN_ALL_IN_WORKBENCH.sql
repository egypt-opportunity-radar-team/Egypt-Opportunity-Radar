-- schema for the processed Egypt Opportunity Radar outputs
-- safe for both fresh installs and in-place upgrades of existing databases (preserves all rows)
SELECT VERSION() AS mysql_server_version;

CREATE DATABASE IF NOT EXISTS egypt_opportunity_radar_v2
    CHARACTER SET utf8mb4
    COLLATE utf8mb4_unicode_ci;
USE egypt_opportunity_radar_v2;

ALTER DATABASE egypt_opportunity_radar_v2
    CHARACTER SET utf8mb4
    COLLATE utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS industries (
    industry_id INT NOT NULL AUTO_INCREMENT,
    isic4 CHAR(4) NOT NULL,
    isic4_name VARCHAR(200) NOT NULL,
    isic4_local_output_usd DECIMAL(24,4) NULL,
    isic4_imports_to_local_output_ratio DECIMAL(16,8) NULL,
    isic4_local_data_flag VARCHAR(40) NOT NULL,
    PRIMARY KEY (industry_id),
    UNIQUE KEY uq_industries_isic4 (isic4)
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS products (
    product_id INT NOT NULL AUTO_INCREMENT,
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
    imp_change_22_25_pct DECIMAL(18,8) NULL,
    imp_cagr_22_25_pct DECIMAL(18,8) NULL,
    exp_cagr_22_25_pct DECIMAL(18,8) NULL,
    export_import_ratio_2025 DECIMAL(18,10) NULL,
    export_import_ratio_4y DECIMAL(18,10) NULL,
    avg_imports_4y_usd DECIMAL(24,4) NULL,
    avg_exports_4y_usd DECIMAL(24,4) NULL,
    size_tier VARCHAR(8) NULL,
    bn_hs6_main_supplier VARCHAR(120) NULL,
    supplier_concentrated TINYINT(1) NOT NULL,
    isic4 CHAR(4) NULL,
    industry_id INT NULL,
    in_imc_guide TINYINT(1) NOT NULL,
    bn_hs6_supplier_share_pct DECIMAL(14,6) NULL,
    PRIMARY KEY (product_id),
    UNIQUE KEY uq_products_hs6 (hs6),
    KEY idx_products_scope_imports (analysis_scope, imp_2025_usd),
    KEY idx_products_tier_average (size_tier, avg_imports_4y_usd),
    KEY idx_products_supplier_flag (supplier_concentrated),
    KEY idx_products_isic4 (isic4),
    KEY idx_products_industry_id (industry_id),
    CONSTRAINT fk_products_industry
        FOREIGN KEY (industry_id) REFERENCES industries (industry_id)
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS sectors (
    sector_id INT NOT NULL AUTO_INCREMENT,
    sector_name VARCHAR(180) NOT NULL,
    PRIMARY KEY (sector_id),
    UNIQUE KEY uq_sectors_sector_name (sector_name)
) ENGINE=InnoDB;

-- DEFAULT 0 is only a placeholder: the trigger below replaces it with the real ids
CREATE TABLE IF NOT EXISTS sector_product_map (
    sector_product_id INT NOT NULL AUTO_INCREMENT,
    sector_id INT NOT NULL DEFAULT 0,
    product_id INT NOT NULL DEFAULT 0,
    sector_name VARCHAR(180) NOT NULL,
    hs6_code CHAR(6) NOT NULL,
    PRIMARY KEY (sector_product_id),
    UNIQUE KEY uq_sector_product (sector_id, product_id),
    KEY idx_sector_product_hs6 (hs6_code),
    CONSTRAINT fk_sector_product_sector
        FOREIGN KEY (sector_id) REFERENCES sectors (sector_id),
    CONSTRAINT fk_sector_product_product
        FOREIGN KEY (product_id) REFERENCES products (product_id)
) ENGINE=InnoDB;

-- in-place migration for existing databases that still use natural keys or older column sets
DROP PROCEDURE IF EXISTS sp_eor_exec_sql;
DROP PROCEDURE IF EXISTS sp_eor_migrate_v2_schema;

DELIMITER //
CREATE PROCEDURE sp_eor_exec_sql(IN p_sql TEXT)
BEGIN
    SET @eor_dyn_sql = p_sql;
    PREPARE eor_stmt FROM @eor_dyn_sql;
    EXECUTE eor_stmt;
    DEALLOCATE PREPARE eor_stmt;
END //

CREATE PROCEDURE sp_eor_migrate_v2_schema()
BEGIN
    DECLARE v_db VARCHAR(64) DEFAULT DATABASE();
    DECLARE v_old_safe INT DEFAULT @@SQL_SAFE_UPDATES;
    DECLARE v_needs_fk_rebuild INT DEFAULT 0;

    SET SQL_SAFE_UPDATES = 0;

    -- detect whether any table still lacks its new surrogate key or uses old FK columns
    SELECT COUNT(*) INTO v_needs_fk_rebuild
    FROM (
        SELECT 1 FROM information_schema.COLUMNS
         WHERE TABLE_SCHEMA = v_db AND TABLE_NAME = 'industries' AND COLUMN_NAME = 'industry_id'
        HAVING COUNT(*) = 0
        UNION ALL
        SELECT 1 FROM information_schema.COLUMNS
         WHERE TABLE_SCHEMA = v_db AND TABLE_NAME = 'products' AND COLUMN_NAME = 'industry_id'
        HAVING COUNT(*) = 0
        UNION ALL
        SELECT 1 FROM information_schema.COLUMNS
         WHERE TABLE_SCHEMA = v_db AND TABLE_NAME = 'sectors' AND COLUMN_NAME = 'sector_id'
        HAVING COUNT(*) = 0
        UNION ALL
        SELECT 1 FROM information_schema.COLUMNS
         WHERE TABLE_SCHEMA = v_db AND TABLE_NAME = 'sector_product_map' AND COLUMN_NAME = 'sector_product_id'
        HAVING COUNT(*) = 0
    ) AS missing_cols;

    IF v_needs_fk_rebuild > 0 THEN
        -- drop existing FKs before changing PKs and collations
        IF EXISTS (
            SELECT 1 FROM information_schema.TABLE_CONSTRAINTS
             WHERE CONSTRAINT_SCHEMA = v_db AND TABLE_NAME = 'sector_product_map'
               AND CONSTRAINT_NAME = 'fk_sector_product_sector' AND CONSTRAINT_TYPE = 'FOREIGN KEY'
        ) THEN
            CALL sp_eor_exec_sql('ALTER TABLE sector_product_map DROP FOREIGN KEY fk_sector_product_sector');
        END IF;

        IF EXISTS (
            SELECT 1 FROM information_schema.TABLE_CONSTRAINTS
             WHERE CONSTRAINT_SCHEMA = v_db AND TABLE_NAME = 'sector_product_map'
               AND CONSTRAINT_NAME = 'fk_sector_product_product' AND CONSTRAINT_TYPE = 'FOREIGN KEY'
        ) THEN
            CALL sp_eor_exec_sql('ALTER TABLE sector_product_map DROP FOREIGN KEY fk_sector_product_product');
        END IF;

        IF EXISTS (
            SELECT 1 FROM information_schema.TABLE_CONSTRAINTS
             WHERE CONSTRAINT_SCHEMA = v_db AND TABLE_NAME = 'products'
               AND CONSTRAINT_NAME = 'fk_products_industry' AND CONSTRAINT_TYPE = 'FOREIGN KEY'
        ) THEN
            CALL sp_eor_exec_sql('ALTER TABLE products DROP FOREIGN KEY fk_products_industry');
        END IF;
    END IF;

    -- align table collations while FKs are detached (only when needed)
    IF v_needs_fk_rebuild > 0 THEN
        CALL sp_eor_exec_sql('ALTER TABLE industries CONVERT TO CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci');
        CALL sp_eor_exec_sql('ALTER TABLE products CONVERT TO CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci');
        CALL sp_eor_exec_sql('ALTER TABLE sectors CONVERT TO CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci');
        CALL sp_eor_exec_sql('ALTER TABLE sector_product_map CONVERT TO CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci');
    END IF;

    -- 1. industries
    IF NOT EXISTS (
        SELECT 1 FROM information_schema.COLUMNS
         WHERE TABLE_SCHEMA = v_db AND TABLE_NAME = 'industries' AND COLUMN_NAME = 'industry_id'
    ) THEN
        CALL sp_eor_exec_sql(
            'ALTER TABLE industries
                DROP PRIMARY KEY,
                ADD COLUMN industry_id INT NOT NULL AUTO_INCREMENT FIRST,
                ADD PRIMARY KEY (industry_id),
                ADD UNIQUE KEY uq_industries_isic4 (isic4)'
        );
    END IF;
    CALL sp_eor_exec_sql(
        'ALTER TABLE industries
            MODIFY COLUMN isic4_imports_to_local_output_ratio DECIMAL(16,8) NULL'
    );

    -- 2. products
    IF NOT EXISTS (
        SELECT 1 FROM information_schema.COLUMNS
         WHERE TABLE_SCHEMA = v_db AND TABLE_NAME = 'products' AND COLUMN_NAME = 'product_id'
    ) THEN
        CALL sp_eor_exec_sql(
            'ALTER TABLE products
                DROP PRIMARY KEY,
                ADD COLUMN product_id INT NOT NULL AUTO_INCREMENT FIRST,
                ADD PRIMARY KEY (product_id),
                ADD UNIQUE KEY uq_products_hs6 (hs6)'
        );
    END IF;

    IF NOT EXISTS (
        SELECT 1 FROM information_schema.COLUMNS
         WHERE TABLE_SCHEMA = v_db AND TABLE_NAME = 'products' AND COLUMN_NAME = 'imp_change_22_25_pct'
    ) THEN
        CALL sp_eor_exec_sql('ALTER TABLE products ADD COLUMN imp_change_22_25_pct DECIMAL(18,8) NULL AFTER exp_2025_usd');
    END IF;

    CALL sp_eor_exec_sql('ALTER TABLE products MODIFY COLUMN imp_cagr_22_25_pct DECIMAL(18,8) NULL');

    IF NOT EXISTS (
        SELECT 1 FROM information_schema.COLUMNS
         WHERE TABLE_SCHEMA = v_db AND TABLE_NAME = 'products' AND COLUMN_NAME = 'exp_cagr_22_25_pct'
    ) THEN
        CALL sp_eor_exec_sql('ALTER TABLE products ADD COLUMN exp_cagr_22_25_pct DECIMAL(18,8) NULL AFTER imp_cagr_22_25_pct');
    END IF;

    CALL sp_eor_exec_sql('ALTER TABLE products MODIFY COLUMN export_import_ratio_2025 DECIMAL(18,10) NULL');

    IF NOT EXISTS (
        SELECT 1 FROM information_schema.COLUMNS
         WHERE TABLE_SCHEMA = v_db AND TABLE_NAME = 'products' AND COLUMN_NAME = 'export_import_ratio_4y'
    ) THEN
        CALL sp_eor_exec_sql('ALTER TABLE products ADD COLUMN export_import_ratio_4y DECIMAL(18,10) NULL AFTER export_import_ratio_2025');
    END IF;

    IF NOT EXISTS (
        SELECT 1 FROM information_schema.COLUMNS
         WHERE TABLE_SCHEMA = v_db AND TABLE_NAME = 'products' AND COLUMN_NAME = 'avg_imports_4y_usd'
    ) THEN
        CALL sp_eor_exec_sql('ALTER TABLE products ADD COLUMN avg_imports_4y_usd DECIMAL(24,4) NULL AFTER export_import_ratio_4y');
    END IF;

    IF NOT EXISTS (
        SELECT 1 FROM information_schema.COLUMNS
         WHERE TABLE_SCHEMA = v_db AND TABLE_NAME = 'products' AND COLUMN_NAME = 'avg_exports_4y_usd'
    ) THEN
        CALL sp_eor_exec_sql('ALTER TABLE products ADD COLUMN avg_exports_4y_usd DECIMAL(24,4) NULL AFTER avg_imports_4y_usd');
    END IF;

    IF NOT EXISTS (
        SELECT 1 FROM information_schema.COLUMNS
         WHERE TABLE_SCHEMA = v_db AND TABLE_NAME = 'products' AND COLUMN_NAME = 'size_tier'
    ) THEN
        CALL sp_eor_exec_sql('ALTER TABLE products ADD COLUMN size_tier VARCHAR(8) NULL AFTER avg_exports_4y_usd');
    END IF;

    IF NOT EXISTS (
        SELECT 1 FROM information_schema.COLUMNS
         WHERE TABLE_SCHEMA = v_db AND TABLE_NAME = 'products' AND COLUMN_NAME = 'industry_id'
    ) THEN
        CALL sp_eor_exec_sql('ALTER TABLE products ADD COLUMN industry_id INT NULL AFTER isic4');
    END IF;

    IF NOT EXISTS (
        SELECT 1 FROM information_schema.COLUMNS
         WHERE TABLE_SCHEMA = v_db AND TABLE_NAME = 'products' AND COLUMN_NAME = 'bn_hs6_supplier_share_pct'
    ) THEN
        CALL sp_eor_exec_sql('ALTER TABLE products ADD COLUMN bn_hs6_supplier_share_pct DECIMAL(14,6) NULL AFTER in_imc_guide');
    END IF;

    IF NOT EXISTS (
        SELECT 1 FROM information_schema.STATISTICS
         WHERE TABLE_SCHEMA = v_db AND TABLE_NAME = 'products' AND INDEX_NAME = 'idx_products_tier_average'
    ) THEN
        CALL sp_eor_exec_sql('ALTER TABLE products ADD KEY idx_products_tier_average (size_tier, avg_imports_4y_usd)');
    END IF;

    IF NOT EXISTS (
        SELECT 1 FROM information_schema.STATISTICS
         WHERE TABLE_SCHEMA = v_db AND TABLE_NAME = 'products' AND INDEX_NAME = 'idx_products_industry_id'
    ) THEN
        CALL sp_eor_exec_sql('ALTER TABLE products ADD KEY idx_products_industry_id (industry_id)');
    END IF;

    -- backfill industry_id for existing rows
    UPDATE products AS p
    JOIN industries AS i ON i.isic4 = p.isic4
       SET p.industry_id = i.industry_id
     WHERE p.industry_id IS NULL
       AND p.isic4 IS NOT NULL;

    IF NOT EXISTS (
        SELECT 1 FROM information_schema.TABLE_CONSTRAINTS
         WHERE CONSTRAINT_SCHEMA = v_db AND TABLE_NAME = 'products'
           AND CONSTRAINT_NAME = 'fk_products_industry' AND CONSTRAINT_TYPE = 'FOREIGN KEY'
    ) THEN
        CALL sp_eor_exec_sql(
            'ALTER TABLE products ADD CONSTRAINT fk_products_industry FOREIGN KEY (industry_id) REFERENCES industries (industry_id)'
        );
    END IF;

    -- 3. sectors
    IF NOT EXISTS (
        SELECT 1 FROM information_schema.COLUMNS
         WHERE TABLE_SCHEMA = v_db AND TABLE_NAME = 'sectors' AND COLUMN_NAME = 'sector_id'
    ) THEN
        CALL sp_eor_exec_sql(
            'ALTER TABLE sectors
                DROP PRIMARY KEY,
                ADD COLUMN sector_id INT NOT NULL AUTO_INCREMENT FIRST,
                ADD PRIMARY KEY (sector_id),
                ADD UNIQUE KEY uq_sectors_sector_name (sector_name)'
        );
    END IF;

    -- 4. sector_product_map
    IF NOT EXISTS (
        SELECT 1 FROM information_schema.COLUMNS
         WHERE TABLE_SCHEMA = v_db AND TABLE_NAME = 'sector_product_map' AND COLUMN_NAME = 'sector_product_id'
    ) THEN
        CALL sp_eor_exec_sql(
            'ALTER TABLE sector_product_map
                DROP PRIMARY KEY,
                ADD COLUMN sector_product_id INT NOT NULL AUTO_INCREMENT FIRST,
                ADD COLUMN sector_id INT NOT NULL DEFAULT 0 AFTER sector_product_id,
                ADD COLUMN product_id INT NOT NULL DEFAULT 0 AFTER sector_id,
                ADD PRIMARY KEY (sector_product_id)'
        );
    END IF;

    -- backfill sector_id and product_id for existing rows
    UPDATE sector_product_map AS sm
    JOIN sectors AS s ON s.sector_name = sm.sector_name
    JOIN products AS p ON p.hs6 = sm.hs6_code
       SET sm.sector_id = s.sector_id,
           sm.product_id = p.product_id
     WHERE sm.sector_id = 0 OR sm.product_id = 0;

    IF NOT EXISTS (
        SELECT 1 FROM information_schema.STATISTICS
         WHERE TABLE_SCHEMA = v_db AND TABLE_NAME = 'sector_product_map' AND INDEX_NAME = 'uq_sector_product'
    ) THEN
        CALL sp_eor_exec_sql('ALTER TABLE sector_product_map ADD UNIQUE KEY uq_sector_product (sector_id, product_id)');
    END IF;

    IF NOT EXISTS (
        SELECT 1 FROM information_schema.TABLE_CONSTRAINTS
         WHERE CONSTRAINT_SCHEMA = v_db AND TABLE_NAME = 'sector_product_map'
           AND CONSTRAINT_NAME = 'fk_sector_product_sector' AND CONSTRAINT_TYPE = 'FOREIGN KEY'
    ) THEN
        CALL sp_eor_exec_sql(
            'ALTER TABLE sector_product_map ADD CONSTRAINT fk_sector_product_sector FOREIGN KEY (sector_id) REFERENCES sectors (sector_id)'
        );
    END IF;

    IF NOT EXISTS (
        SELECT 1 FROM information_schema.TABLE_CONSTRAINTS
         WHERE CONSTRAINT_SCHEMA = v_db AND TABLE_NAME = 'sector_product_map'
           AND CONSTRAINT_NAME = 'fk_sector_product_product' AND CONSTRAINT_TYPE = 'FOREIGN KEY'
    ) THEN
        CALL sp_eor_exec_sql(
            'ALTER TABLE sector_product_map ADD CONSTRAINT fk_sector_product_product FOREIGN KEY (product_id) REFERENCES products (product_id)'
        );
    END IF;

    SET SQL_SAFE_UPDATES = v_old_safe;
END //
DELIMITER ;

CALL sp_eor_migrate_v2_schema();
DROP PROCEDURE IF EXISTS sp_eor_migrate_v2_schema;
DROP PROCEDURE IF EXISTS sp_eor_exec_sql;

-- the ids are filled automatically from the codes, so the loading code keeps working
DROP TRIGGER IF EXISTS trg_products_fill_industry_id;
CREATE TRIGGER trg_products_fill_industry_id
BEFORE INSERT ON products FOR EACH ROW
SET NEW.industry_id = COALESCE(
    NEW.industry_id,
    (SELECT i.industry_id FROM industries AS i WHERE i.isic4 = NEW.isic4)
);

DROP TRIGGER IF EXISTS trg_sector_product_map_fill_ids;
CREATE TRIGGER trg_sector_product_map_fill_ids
BEFORE INSERT ON sector_product_map FOR EACH ROW
SET NEW.sector_id = (SELECT s.sector_id FROM sectors AS s WHERE s.sector_name = NEW.sector_name),
    NEW.product_id = (SELECT p.product_id FROM products AS p WHERE p.hs6 = NEW.hs6_code);

DROP VIEW IF EXISTS v_rule_shortlist;
DROP VIEW IF EXISTS v_manufactured_products;
DROP VIEW IF EXISTS v_products_with_flags;

CREATE VIEW v_products_with_flags AS
SELECT p.*, i.isic4_name, i.isic4_local_output_usd,
       i.isic4_imports_to_local_output_ratio, i.isic4_local_data_flag,
       CASE WHEN p.analysis_scope = 'manufactured'
              AND p.hs6 NOT IN ('880510', '999999') THEN 1 ELSE 0 END AS in_scope,
       CASE WHEN i.isic4_local_data_flag = 'ok' THEN 1 ELSE 0 END AS local_gap_reliable,
       CASE WHEN EXISTS (
           SELECT 1 FROM sector_product_map AS sm WHERE sm.product_id = p.product_id
       ) THEN 1 ELSE 0 END AS in_sector,
       p.in_imc_guide AS in_guide
FROM products AS p
LEFT JOIN industries AS i ON i.industry_id = p.industry_id;

CREATE VIEW v_manufactured_products AS
SELECT * FROM v_products_with_flags WHERE in_scope = 1;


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


-- run this analysis in mysql workbench
-- requires MySQL 8.0 or newer
-- requires python score exports first
USE egypt_opportunity_radar_v2;

SELECT VERSION() AS mysql_server_version;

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

CREATE TEMPORARY TABLE eor_product_scores (
    hs6 CHAR(6) NOT NULL PRIMARY KEY,
    size_tier VARCHAR(8) NOT NULL,
    avg_imports_4y_usd DECIMAL(24,6) NOT NULL,
    avg_exports_4y_usd DECIMAL(24,6) NOT NULL,
    imp_change_22_25_pct DECIMAL(18,8) NULL,
    imp_cagr_22_25_pct DECIMAL(18,8) NULL,
    exp_cagr_22_25_pct DECIMAL(18,8) NULL,
    export_import_ratio_2025 DECIMAL(18,10) NULL,
    export_import_ratio_4y DECIMAL(18,10) NULL,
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
    imp_growth_method VARCHAR(30) NOT NULL,
    exp_growth_metric_pct DECIMAL(18,8) NULL,
    exp_growth_method VARCHAR(30) NOT NULL,
    import_growth_not_calculable TINYINT(1) NOT NULL,
    export_growth_not_calculable TINYINT(1) NOT NULL,
    export_position_not_calculable TINYINT(1) NOT NULL,
    local_output_missing TINYINT(1) NOT NULL,
    local_ratio_missing TINYINT(1) NOT NULL,
    import_size_outlier TINYINT(1) NOT NULL,
    import_growth_outlier TINYINT(1) NOT NULL,
    export_growth_outlier TINYINT(1) NOT NULL
) ENGINE=InnoDB;

-- load score results created by python
LOAD DATA LOCAL INFILE 'd:/cleaning(3)/FINAL/Afinal/data/scores data/analysis_product_scores.csv'
INTO TABLE eor_product_scores
CHARACTER SET utf8mb4
FIELDS TERMINATED BY ','
OPTIONALLY ENCLOSED BY '"'
ESCAPED BY '\\'
LINES TERMINATED BY '\n'
IGNORE 1 LINES
(
    hs6, size_tier, avg_imports_4y_usd, avg_exports_4y_usd,
    @imp_change, @imp_cagr, @exp_cagr, @ratio_2025, @ratio_4y,
    import_substitution_score, import_substitution_rank,
    export_capability_score, export_capability_rank, evidence_confidence_score,
    import_score_percentile_rank, export_score_percentile_rank,
    import_substitution_cutoff, export_capability_cutoff,
    import_score_priority, export_score_priority, candidate, shortlist_type,
    @supplier_share_for_score, supplier_share_imputed, supplier_share_unavailable,
    @supplier_share_imputation_source, @imp_growth_metric_pct, imp_growth_method,
    @exp_growth_metric_pct, exp_growth_method,
    import_growth_not_calculable, export_growth_not_calculable,
    export_position_not_calculable, local_output_missing, local_ratio_missing,
    @import_size_outlier, @import_growth_outlier, @export_growth_outlier
)
SET
    imp_change_22_25_pct = NULLIF(@imp_change, ''),
    imp_cagr_22_25_pct = NULLIF(@imp_cagr, ''),
    exp_cagr_22_25_pct = NULLIF(@exp_cagr, ''),
    export_import_ratio_2025 = NULLIF(@ratio_2025, ''),
    export_import_ratio_4y = NULLIF(@ratio_4y, ''),
    supplier_share_for_score = NULLIF(@supplier_share_for_score, ''),
    supplier_share_imputation_source = NULLIF(@supplier_share_imputation_source, ''),
    imp_growth_metric_pct = NULLIF(@imp_growth_metric_pct, ''),
    exp_growth_metric_pct = NULLIF(@exp_growth_metric_pct, ''),
    import_size_outlier = CASE WHEN LOWER(@import_size_outlier) IN ('true', '1') THEN 1 ELSE 0 END,
    import_growth_outlier = CASE WHEN LOWER(@import_growth_outlier) IN ('true', '1') THEN 1 ELSE 0 END,
    export_growth_outlier = CASE WHEN LOWER(@export_growth_outlier) IN ('true', '1') THEN 1 ELSE 0 END;

-- store the exact weights used by python
CREATE TEMPORARY TABLE eor_score_weights (
    score_model VARCHAR(40) NOT NULL,
    component VARCHAR(80) NOT NULL,
    weight_pct DECIMAL(12,8) NOT NULL,
    PRIMARY KEY (score_model, component)
) ENGINE=InnoDB;

LOAD DATA LOCAL INFILE 'd:/cleaning(3)/FINAL/Afinal/data/scores data/score_model_weights.csv'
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

SELECT
    SUM(import_score_priority <> (import_substitution_score >= import_substitution_cutoff)) AS import_flag_mismatches,
    SUM(export_score_priority <> (export_capability_score >= export_capability_cutoff)) AS export_flag_mismatches,
    SUM(candidate <> (import_score_priority OR export_score_priority)) AS shortlist_flag_mismatches
FROM eor_product_scores;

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

-- q4 summarize cagr and same-class median imputations
SELECT s.size_tier,
       SUM(s.imp_growth_method = 'cagr') AS cagr_products,
       SUM(s.imp_growth_method = 'class_median_imputed') AS class_median_imputed_products,
       SUM(s.import_growth_not_calculable) AS not_calculable_products,
       AVG(s.imp_cagr_22_25_pct) AS average_cagr_pct
FROM eor_product_scores AS s
GROUP BY s.size_tier
ORDER BY FIELD(s.size_tier, 'Big', 'Mid', 'Small');

-- q4 rank the five products with directly calculated import cagr
SELECT p.hs6, p.description, s.size_tier,
       p.imp_2022_usd, p.imp_2025_usd,
       s.imp_cagr_22_25_pct AS import_cagr_pct
FROM v_manufactured_products AS p
JOIN eor_product_scores AS s ON s.hs6 = p.hs6
WHERE s.imp_growth_method = 'cagr'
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

SELECT size_tier,
       COUNT(DISTINCT isic4) AS linked_industries,
       SUM(isic4_local_data_flag = 'ok') AS industries_with_reliable_data,
       SUM(isic4_local_data_flag = 'ok' AND isic4_imports_to_local_output_ratio > 1) AS imports_above_local_output,
       AVG(isic4_local_output_usd) AS average_distinct_industry_output_usd
FROM eor_distinct_industries_by_class
GROUP BY size_tier
ORDER BY FIELD(size_tier, 'Big', 'Mid', 'Small');

SELECT isic4, isic4_name,
       isic4_imports_to_local_output_ratio,
       isic4_local_output_usd
FROM (
    SELECT DISTINCT i.isic4, i.isic4_name,
           i.isic4_imports_to_local_output_ratio,
           i.isic4_local_output_usd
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

SELECT hs6, size_tier, import_substitution_score, import_substitution_rank,
       export_capability_score, evidence_confidence_score, shortlist_type
FROM eor_product_scores
WHERE import_score_priority = 1
ORDER BY FIELD(size_tier, 'Big', 'Mid', 'Small'), import_substitution_score DESC;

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

SELECT s.hs6, p.description, s.size_tier, s.shortlist_type,
       s.import_substitution_score, s.export_capability_score,
       s.evidence_confidence_score
FROM eor_product_scores AS s
JOIN v_manufactured_products AS p ON p.hs6 = s.hs6
WHERE s.candidate = 1 AND p.in_sector = 0 AND p.in_guide = 0
ORDER BY GREATEST(s.import_substitution_score, s.export_capability_score) DESC, s.hs6
LIMIT 10;

/* section five: final consistency checks */

SELECT
    COUNT(*) AS scored_products,
    SUM(candidate = 1) AS shortlisted_products,
    COUNT(DISTINCT hs6) AS unique_hs6,
    SUM(candidate <> (import_score_priority OR export_score_priority)) AS shortlist_flag_errors,
    SUM(import_substitution_score NOT BETWEEN 0 AND 100
        OR export_capability_score NOT BETWEEN 0 AND 100
        OR evidence_confidence_score NOT BETWEEN 0 AND 100) AS out_of_range_scores
FROM eor_product_scores;

SELECT s.hs6, s.size_tier, s.shortlist_type,
       s.import_substitution_score, s.export_capability_score,
       s.evidence_confidence_score
FROM eor_product_scores AS s
JOIN v_manufactured_products AS p ON p.hs6 = s.hs6
WHERE s.candidate = 1 AND p.in_sector = 0 AND p.in_guide = 0
ORDER BY FIELD(s.size_tier, 'Big', 'Mid', 'Small'),
         GREATEST(s.import_substitution_score, s.export_capability_score) DESC;
