-- Core WFP market-price dimensions
CREATE TABLE provinces (
    province_id   NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    province_name VARCHAR2(100) NOT NULL UNIQUE
);

CREATE TABLE districts (
    district_id   NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    district_name VARCHAR2(100) NOT NULL,
    province_id   NUMBER NOT NULL REFERENCES provinces(province_id),
    CONSTRAINT uq_district_name_province UNIQUE (district_name, province_id)
);

CREATE TABLE markets (
    market_id   NUMBER PRIMARY KEY,
    market_name VARCHAR2(200) NOT NULL,
    district_id NUMBER NOT NULL REFERENCES districts(district_id),
    latitude    NUMBER(9,6),
    longitude   NUMBER(9,6),
    CONSTRAINT chk_market_latitude
        CHECK (latitude IS NULL OR latitude BETWEEN -90 AND 90),
    CONSTRAINT chk_market_longitude
        CHECK (longitude IS NULL OR longitude BETWEEN -180 AND 180)
);

CREATE TABLE commodity_categories (
    category_id   NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    category_name VARCHAR2(100) NOT NULL UNIQUE
);

CREATE TABLE commodities (
    commodity_id   NUMBER PRIMARY KEY,
    commodity_name VARCHAR2(200) NOT NULL,
    category_id    NUMBER NOT NULL REFERENCES commodity_categories(category_id),
    unit           VARCHAR2(50) NOT NULL,
    unit_type      VARCHAR2(20) NOT NULL,
    -- Set to Y for count-based prices not comparable with weight-based prices.
    is_non_comparable CHAR(1) DEFAULT 'N' NOT NULL,
    CONSTRAINT chk_commodity_unit_type
        CHECK (unit_type IN ('WEIGHT', 'VOLUME', 'PACKAGE', 'COUNT', 'OTHER')),
    CONSTRAINT chk_commodity_comparability CHECK (is_non_comparable IN ('Y', 'N'))
);

-- One row per WFP market/commodity observation. Source unit is held on the
-- commodity because each WFP commodity_id has one unit in the inspected file.
CREATE TABLE food_prices (
    price_id     NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    market_id    NUMBER NOT NULL REFERENCES markets(market_id),
    commodity_id NUMBER NOT NULL REFERENCES commodities(commodity_id),
    price_date   DATE NOT NULL,
    price_rwf    NUMBER(12,2) NOT NULL,
    price_usd    NUMBER(10,4),
    price_flag   VARCHAR2(30) NOT NULL,
    price_type   VARCHAR2(20) NOT NULL,
    CONSTRAINT chk_food_price_rwf CHECK (price_rwf > 0),
    CONSTRAINT chk_food_price_usd CHECK (price_usd IS NULL OR price_usd >= 0),
    CONSTRAINT chk_food_price_type CHECK (price_type IN ('Retail', 'Wholesale'))
);

CREATE INDEX idx_food_prices_market_date
    ON food_prices (market_id, price_date);

CREATE INDEX idx_food_prices_commodity_date
    ON food_prices (commodity_id, price_date);

-- Flags do not remove or alter the corresponding observation in FOOD_PRICES.
CREATE TABLE price_outliers_log (
    log_id            NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    price_id          NUMBER REFERENCES food_prices(price_id),
    source_row_id     NUMBER NOT NULL,
    flag_reason       VARCHAR2(500) NOT NULL,
    loaded_at         TIMESTAMP DEFAULT SYSTIMESTAMP NOT NULL
);

-- Agrifin farmer and credit domain
CREATE TABLE farmers (
    farmer_id     NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    name          VARCHAR2(200) NOT NULL,
    district_id   NUMBER REFERENCES districts(district_id),
    status        VARCHAR2(20) DEFAULT 'ACTIVE' NOT NULL,
    registered_at TIMESTAMP DEFAULT SYSTIMESTAMP NOT NULL,
    CONSTRAINT chk_farmer_status CHECK (status IN ('ACTIVE', 'INACTIVE'))
);

-- A separate random token supports stable AI references without exposing farmer_id.
CREATE TABLE farmer_pseudonyms (
    farmer_id    NUMBER PRIMARY KEY REFERENCES farmers(farmer_id),
    pseudonym_id RAW(16) DEFAULT SYS_GUID() NOT NULL UNIQUE,
    created_at   TIMESTAMP DEFAULT SYSTIMESTAMP NOT NULL
);

CREATE TABLE harvest_seasons (
    season_code       VARCHAR2(20) PRIMARY KEY,
    season_start_date DATE NOT NULL,
    season_end_date   DATE NOT NULL,
    CONSTRAINT uq_harvest_season_start UNIQUE (season_start_date),
    CONSTRAINT chk_harvest_season_dates
        CHECK (season_end_date > season_start_date)
);

CREATE TABLE commodity_price_policies (
    commodity_id       NUMBER PRIMARY KEY REFERENCES commodities(commodity_id),
    minimum_price_rwf  NUMBER(12,2) NOT NULL,
    agreed_price_rwf   NUMBER(12,2) NOT NULL,
    maximum_price_rwf  NUMBER(12,2) NOT NULL,
    updated_by         VARCHAR2(100) NOT NULL,
    updated_at         TIMESTAMP DEFAULT SYSTIMESTAMP NOT NULL,
    CONSTRAINT chk_commodity_policy_prices CHECK (
        minimum_price_rwf > 0
        AND minimum_price_rwf <= agreed_price_rwf
        AND agreed_price_rwf <= maximum_price_rwf
    )
);

CREATE TABLE harvests (
    harvest_id          NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    farmer_id           NUMBER NOT NULL REFERENCES farmers(farmer_id),
    commodity_id        NUMBER NOT NULL REFERENCES commodities(commodity_id),
    season_code         VARCHAR2(20) NOT NULL
                            REFERENCES harvest_seasons(season_code),
    harvest_date        DATE NOT NULL,
    quantity_kg         NUMBER(10,2) NOT NULL,
    listing_price       NUMBER(12,2),
    wfp_benchmark_price NUMBER(12,2),
    deviation_flag      CHAR(1) DEFAULT 'N' NOT NULL,
    verification_status VARCHAR2(20) DEFAULT 'PENDING' NOT NULL,
    verified_by         VARCHAR2(100),
    verified_at         TIMESTAMP,
    review_notes        VARCHAR2(1000),
    CONSTRAINT chk_harvest_quantity CHECK (quantity_kg > 0),
    CONSTRAINT chk_harvest_listing_price
        CHECK (listing_price IS NULL OR listing_price > 0),
    CONSTRAINT chk_harvest_benchmark_price
        CHECK (wfp_benchmark_price IS NULL OR wfp_benchmark_price > 0),
    CONSTRAINT chk_harvest_deviation_flag CHECK (deviation_flag IN ('Y', 'N')),
    CONSTRAINT chk_harvest_verification_status
        CHECK (verification_status IN ('PENDING', 'VERIFIED', 'REJECTED'))
);

CREATE TABLE harvest_price_deviation_log (
        deviation_id          NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
        farmer_id             NUMBER NOT NULL,
        commodity_id          NUMBER NOT NULL,
        season_code           VARCHAR2(20) NOT NULL,
        listing_price_rwf     NUMBER(12,2) NOT NULL,
        benchmark_price_rwf   NUMBER(12,2) NOT NULL,
        deviation_pct         NUMBER(8,2) NOT NULL,
        actor_username        VARCHAR2(100) NOT NULL,
        attempted_at          TIMESTAMP DEFAULT SYSTIMESTAMP NOT NULL,
        CONSTRAINT chk_harvest_deviation_benchmark CHECK (
            listing_price_rwf > 0 AND benchmark_price_rwf > 0
        )
);

CREATE TABLE harvest_sales (
    sale_id          NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    harvest_id       NUMBER NOT NULL REFERENCES harvests(harvest_id),
    quantity_kg      NUMBER(10,2) NOT NULL,
    price_per_kg     NUMBER(12,2) NOT NULL,
    gross_amount_rwf NUMBER(14,2) NOT NULL,
    sold_at          TIMESTAMP DEFAULT SYSTIMESTAMP NOT NULL,
    CONSTRAINT chk_harvest_sale_quantity CHECK (quantity_kg > 0),
    CONSTRAINT chk_harvest_sale_price CHECK (price_per_kg > 0),
    CONSTRAINT chk_harvest_sale_gross CHECK (
        gross_amount_rwf = ROUND(quantity_kg * price_per_kg, 2)
    )
);

CREATE INDEX idx_harvest_sales_harvest ON harvest_sales (harvest_id, sold_at);

CREATE TABLE loans (
    loan_id       NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    farmer_id     NUMBER NOT NULL REFERENCES farmers(farmer_id),
    amount        NUMBER(12,2) NOT NULL,
    interest_rate NUMBER(5,2) NOT NULL,
    status        VARCHAR2(20) DEFAULT 'PENDING' NOT NULL,
    applied_at    TIMESTAMP DEFAULT SYSTIMESTAMP NOT NULL,
    approved_at   TIMESTAMP,
    reviewed_by   VARCHAR2(100),
    reviewed_at   TIMESTAMP,
    review_notes  VARCHAR2(1000),
    disbursed_at  TIMESTAMP,
    loan_purpose  VARCHAR2(1000),
    target_commodity_id NUMBER REFERENCES commodities(commodity_id),
    CONSTRAINT chk_loan_amount CHECK (amount > 0),
    CONSTRAINT chk_loan_interest_rate CHECK (interest_rate BETWEEN 0 AND 100),
    CONSTRAINT chk_loan_status
        CHECK (status IN ('PENDING', 'APPROVED', 'REJECTED', 'DISBURSED', 'CLOSED'))
);

CREATE TABLE repayments (
    repayment_id NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    loan_id      NUMBER NOT NULL REFERENCES loans(loan_id),
    amount_paid  NUMBER(12,2) NOT NULL,
    payment_date DATE NOT NULL,
    paid_at      TIMESTAMP DEFAULT SYSTIMESTAMP NOT NULL,
    CONSTRAINT chk_repayment_amount CHECK (amount_paid > 0)
);

CREATE TABLE transaction_audit (
    audit_id    NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    table_name  VARCHAR2(100) NOT NULL,
    action      VARCHAR2(10) NOT NULL,
    old_values  CLOB,
    new_values  CLOB,
    changed_by  VARCHAR2(100) DEFAULT USER NOT NULL,
    changed_at  TIMESTAMP DEFAULT SYSTIMESTAMP NOT NULL,
    CONSTRAINT chk_transaction_audit_action
        CHECK (action IN ('INSERT', 'UPDATE', 'DELETE'))
);
