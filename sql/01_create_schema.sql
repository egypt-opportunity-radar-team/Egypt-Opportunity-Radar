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
