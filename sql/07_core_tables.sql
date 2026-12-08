-- 07_core_tables.sql
-- Clean tables that the PL/SQL loader will fill from the staging tables.
-- Requires: categories (from 01_tables.sql).

-- Replace the first, thinner medicines table (an error "table does not exist" is fine)
DROP TABLE medicine_packages PURGE;
DROP TABLE medicines PURGE;

CREATE TABLE medicines (
    medicine_id           NUMBER GENERATED ALWAYS AS IDENTITY CONSTRAINT pk_medicines PRIMARY KEY,
    fda_product_id        VARCHAR2(100)  NOT NULL CONSTRAINT uq_med_product UNIQUE,
    product_ndc           VARCHAR2(30)   NOT NULL,
    brand_name            VARCHAR2(500)  NOT NULL,
    generic_name          VARCHAR2(1000),
    dosage_form           VARCHAR2(200),
    route_name            VARCHAR2(500),
    substance_name        VARCHAR2(2000),
    labeler_name          VARCHAR2(500),
    category_id           NUMBER         NOT NULL,
    dispensing_type       VARCHAR2(30)   NOT NULL,
    dispensing_reason     VARCHAR2(200),
    dea_schedule          VARCHAR2(20),
    rw_category           VARCHAR2(20),
    marketing_start_date  DATE           NOT NULL,
    marketing_end_date    DATE,
    CONSTRAINT fk_med_category FOREIGN KEY (category_id) REFERENCES categories (category_id),
    CONSTRAINT ck_med_dispensing CHECK (dispensing_type IN ('OTC','PRESCRIPTION','SPECIAL_AUTH','PROHIBITED')),
    CONSTRAINT ck_med_rwcat CHECK (rw_category IS NULL OR rw_category IN ('VERY_SEVERE','SEVERE','SIMPLE')),
    CONSTRAINT ck_med_dates CHECK (marketing_end_date IS NULL OR marketing_end_date >= marketing_start_date)
);

CREATE TABLE medicine_packages (
    package_id           NUMBER GENERATED ALWAYS AS IDENTITY CONSTRAINT pk_med_packages PRIMARY KEY,
    medicine_id          NUMBER         NOT NULL,
    ndc_package_code     VARCHAR2(30)   NOT NULL CONSTRAINT uq_pkg_ndc UNIQUE,
    package_description  VARCHAR2(2000),
    start_date           DATE,
    end_date             DATE,
    is_sample            VARCHAR2(1)    DEFAULT 'N' NOT NULL,
    CONSTRAINT fk_pkg_medicine FOREIGN KEY (medicine_id) REFERENCES medicines (medicine_id),
    CONSTRAINT ck_pkg_sample CHECK (is_sample IN ('Y','N')),
    CONSTRAINT ck_pkg_dates CHECK (end_date IS NULL OR start_date IS NULL OR end_date >= start_date)
);

SELECT table_name FROM user_tables ORDER BY 1;
SELECT producttypename, proprietaryname,
       SUBSTR(substancename, INSTR(UPPER(substancename),'OPIUM') - 15, 60) AS around_opium
FROM stg_product_ext
WHERE REGEXP_LIKE(UPPER(substancename), '(^|[^A-Z])OPIUM([^A-Z]|$)')
FETCH FIRST 12 ROWS ONLY;

DESC categories;

SELECT COUNT(*) FROM stg_product_ext WHERE UPPER(substancename) LIKE '%OXYBATE%';