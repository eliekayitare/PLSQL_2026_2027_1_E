-- ============================================================================
-- PHASE 1: AgriFin Production Schema (12+ Tables)
-- Student: Abumukiza Leon Christian | ID: 26478
-- Branch: 26478_Abumukiza_Leon_Christian_project
-- NOTE: MARKETS.WFP_MARKET_ID maps production markets to Phase 2 WFP source IDs.
-- ============================================================================

-- 1. MARKETS (Geospatial reference for price validation)
CREATE TABLE markets (
    market_id       NUMBER GENERATED ALWAYS AS IDENTITY,
    wfp_market_id   NUMBER,
    name            VARCHAR2(100) NOT NULL UNIQUE,
    district        VARCHAR2(50) NOT NULL,      -- admin2 from WFP
    province        VARCHAR2(50) NOT NULL,      -- admin1 from WFP
    latitude        NUMBER(9,6),
    longitude       NUMBER(9,6),
    is_active       CHAR(1) DEFAULT 'Y' CHECK (is_active IN ('Y','N')),
    created_at      TIMESTAMP DEFAULT SYSTIMESTAMP,
    CONSTRAINT pk_markets PRIMARY KEY (market_id)
);

CREATE UNIQUE INDEX idx_markets_wfp_id ON markets(wfp_market_id);

-- 2. COMMODITIES (Standardized crop/product list)
CREATE TABLE commodities (
    commodity_id    NUMBER GENERATED ALWAYS AS IDENTITY,
    name            VARCHAR2(100) NOT NULL UNIQUE,  -- e.g., 'MAIZE', 'BEANS'
    category        VARCHAR2(50) NOT NULL,          -- 'CEREALS', 'PULSES'
    unit_standard   VARCHAR2(20) DEFAULT 'KG' NOT NULL,
    CONSTRAINT pk_commodities PRIMARY KEY (commodity_id)
);

-- Daily reference prices maintained by authorized market officers.
CREATE TABLE market_price_benchmarks (
    benchmark_id    NUMBER GENERATED ALWAYS AS IDENTITY,
    market_id       NUMBER NOT NULL,
    commodity_id    NUMBER NOT NULL,
    benchmark_date  DATE NOT NULL,
    price_rwf       NUMBER(10,2) NOT NULL CHECK (price_rwf > 0),
    recorded_by     VARCHAR2(50) NOT NULL,
    created_at      TIMESTAMP DEFAULT SYSTIMESTAMP,
    CONSTRAINT pk_market_price_benchmarks PRIMARY KEY (benchmark_id),
    CONSTRAINT uq_market_daily_benchmark
        UNIQUE (market_id, commodity_id, benchmark_date),
    CONSTRAINT fk_benchmark_market FOREIGN KEY (market_id) REFERENCES markets(market_id),
    CONSTRAINT fk_benchmark_commodity FOREIGN KEY (commodity_id) REFERENCES commodities(commodity_id)
);

-- 3. FARMERS (Core user entity with credit tracking)
CREATE TABLE farmers (
    farmer_id       NUMBER GENERATED ALWAYS AS IDENTITY,
    national_id     VARCHAR2(20) NOT NULL UNIQUE,   -- Rwanda ID format
    full_name       VARCHAR2(150) NOT NULL,
    phone           VARCHAR2(15) NOT NULL,
    district        VARCHAR2(50) NOT NULL,
    status          VARCHAR2(20) DEFAULT 'ACTIVE' 
                    CHECK (status IN ('ACTIVE','INACTIVE','SUSPENDED')),
    credit_score    NUMBER(3,0) DEFAULT 50 
                    CHECK (credit_score BETWEEN 0 AND 100),
    registered_at   TIMESTAMP DEFAULT SYSTIMESTAMP,
    CONSTRAINT pk_farmers PRIMARY KEY (farmer_id)
);

-- 4. HARVESTS (Links farmers to validated market prices)
CREATE TABLE harvests (
    harvest_id      NUMBER GENERATED ALWAYS AS IDENTITY,
    farmer_id       NUMBER NOT NULL,
    market_id       NUMBER NOT NULL,
    commodity_id    NUMBER NOT NULL,
    quantity_kg     NUMBER(10,2) NOT NULL CHECK (quantity_kg > 0),
    price_per_kg    NUMBER(10,2) NOT NULL CHECK (price_per_kg > 0),
    harvest_date    DATE NOT NULL,
    season_year     NUMBER(4) NOT NULL CHECK (season_year >= 2020),
    status          VARCHAR2(20) DEFAULT 'PENDING' NOT NULL
                    CHECK (status IN ('PENDING','VERIFIED','REJECTED')),
    created_at      TIMESTAMP DEFAULT SYSTIMESTAMP,
    CONSTRAINT pk_harvests PRIMARY KEY (harvest_id),
    CONSTRAINT fk_harvest_farmer FOREIGN KEY (farmer_id) REFERENCES farmers(farmer_id),
    CONSTRAINT fk_harvest_market FOREIGN KEY (market_id) REFERENCES markets(market_id),
    CONSTRAINT fk_harvest_commodity FOREIGN KEY (commodity_id) REFERENCES commodities(commodity_id)
);

-- 5. LOANS (Micro-credit engine with state management)
CREATE TABLE loans (
    loan_id         NUMBER GENERATED ALWAYS AS IDENTITY,
    farmer_id       NUMBER NOT NULL,
    harvest_id      NUMBER NOT NULL,              -- Collateral linkage
    amount_requested NUMBER(12,2) NOT NULL CHECK (amount_requested > 0),
    amount_approved NUMBER(12,2),
    interest_rate   NUMBER(5,4) NOT NULL CHECK (interest_rate BETWEEN 0 AND 0.15),
    term_months     NUMBER(3) NOT NULL CHECK (term_months BETWEEN 1 AND 24),
    status          VARCHAR2(20) DEFAULT 'APPLICATION' NOT NULL,
    applied_at      TIMESTAMP DEFAULT SYSTIMESTAMP,
    approved_at     TIMESTAMP,
    disbursed_at    TIMESTAMP,
    closed_at       TIMESTAMP,
    CONSTRAINT pk_loans PRIMARY KEY (loan_id),
    CONSTRAINT ck_loans_status CHECK (
        status IN ('APPLICATION','APPROVED','REJECTED','DISBURSED','REPAYING','CLOSED','DEFAULTED')
    ),
    CONSTRAINT fk_loan_farmer FOREIGN KEY (farmer_id) REFERENCES farmers(farmer_id),
    CONSTRAINT fk_loan_harvest FOREIGN KEY (harvest_id) REFERENCES harvests(harvest_id)
);

-- 6. REPAYMENTS (Immutable financial transactions)
CREATE TABLE repayments (
    repayment_id    NUMBER GENERATED ALWAYS AS IDENTITY,
    loan_id         NUMBER NOT NULL,
    amount          NUMBER(12,2) NOT NULL CHECK (amount > 0),
    payment_date    DATE NOT NULL,
    payment_method  VARCHAR2(30) NOT NULL 
                    CHECK (payment_method IN ('MOBILE_MONEY','BANK_TRANSFER','CASH')),
    recorded_by     VARCHAR2(50) NOT NULL,        -- User who recorded
    created_at      TIMESTAMP DEFAULT SYSTIMESTAMP,
    CONSTRAINT pk_repayments PRIMARY KEY (repayment_id),
    CONSTRAINT fk_repayment_loan FOREIGN KEY (loan_id) REFERENCES loans(loan_id)
);

-- 7. TRANSACTION_AUDIT (BR5: Immutable audit trail)
CREATE TABLE transaction_audit (
    audit_id        NUMBER GENERATED ALWAYS AS IDENTITY,
    table_name      VARCHAR2(50) NOT NULL,
    record_id       NUMBER NOT NULL,
    action          VARCHAR2(10) NOT NULL CHECK (action IN ('INSERT','UPDATE','DELETE')),
    old_values      CLOB,                           -- JSON or serialized old state
    new_values      CLOB,                           -- JSON or serialized new state
    changed_by      VARCHAR2(50) NOT NULL,
    changed_at      TIMESTAMP DEFAULT SYSTIMESTAMP,
    CONSTRAINT pk_transaction_audit PRIMARY KEY (audit_id)
);

-- 8. CREDIT_SCORES (BR6: Auto-updated scoring history)
CREATE TABLE credit_scores (
    score_id        NUMBER GENERATED ALWAYS AS IDENTITY,
    farmer_id       NUMBER NOT NULL,
    previous_score  NUMBER(3,0) NOT NULL,
    new_score       NUMBER(3,0) NOT NULL CHECK (new_score BETWEEN 0 AND 100),
    change_reason   VARCHAR2(200) NOT NULL,         -- e.g., 'Full repayment +10pts'
    event_type      VARCHAR2(30) NOT NULL 
                    CHECK (event_type IN ('REPAYMENT','DEFAULT','HARVEST_VERIFICATION')),
    event_id        NUMBER,                         -- Links to the repayment, loan, or harvest event
    scored_at       TIMESTAMP DEFAULT SYSTIMESTAMP,
    CONSTRAINT pk_credit_scores PRIMARY KEY (score_id),
    CONSTRAINT fk_score_farmer FOREIGN KEY (farmer_id) REFERENCES farmers(farmer_id)
);

-- 9. PRICE_DEVIATION_ALERTS (BR2 enforcement log)
CREATE TABLE price_deviation_alerts (
    alert_id        NUMBER GENERATED ALWAYS AS IDENTITY,
    harvest_id      NUMBER NOT NULL,
    submitted_price NUMBER(10,2) NOT NULL,
    benchmark_price NUMBER(10,2) NOT NULL,
    deviation_pct   NUMBER(5,2) NOT NULL,           -- e.g., 25.5 for 25.5%
    resolution      VARCHAR2(30) DEFAULT 'PENDING' 
                    CHECK (resolution IN ('PENDING','APPROVED_EXCEPTION','REJECTED')),
    reviewed_by     VARCHAR2(50),
    reviewed_at     TIMESTAMP,
    created_at      TIMESTAMP DEFAULT SYSTIMESTAMP,
    CONSTRAINT pk_price_alerts PRIMARY KEY (alert_id),
    CONSTRAINT fk_alert_harvest FOREIGN KEY (harvest_id) REFERENCES harvests(harvest_id)
);

-- 10. SYSTEM_CONFIG (Centralized parameters - NO MAGIC NUMBERS)
CREATE TABLE system_config (
    param_name      VARCHAR2(50) PRIMARY KEY,
    param_value     VARCHAR2(200) NOT NULL,
    description     VARCHAR2(300),
    updated_at      TIMESTAMP DEFAULT SYSTIMESTAMP,
    updated_by      VARCHAR2(50) NOT NULL
);

-- 11. USER_ROLES (RBAC foundation)
CREATE TABLE user_roles (
    role_id         NUMBER GENERATED ALWAYS AS IDENTITY,
    role_name       VARCHAR2(30) NOT NULL UNIQUE 
                    CHECK (role_name IN ('FARMER','MARKET_OFFICER','SYSTEM_ADMIN')),
    description     VARCHAR2(200),
    CONSTRAINT pk_user_roles PRIMARY KEY (role_id)
);

-- 12. USER_ACCOUNTS (Links DB users to roles)
CREATE TABLE user_accounts (
    account_id      NUMBER GENERATED ALWAYS AS IDENTITY,
    username        VARCHAR2(50) NOT NULL UNIQUE,
    role_id         NUMBER NOT NULL,
    linked_farmer_id NUMBER,                        -- NULL for officers/admins
    is_active       CHAR(1) DEFAULT 'Y' CHECK (is_active IN ('Y','N')),
    created_at      TIMESTAMP DEFAULT SYSTIMESTAMP,
    CONSTRAINT pk_user_accounts PRIMARY KEY (account_id),
    CONSTRAINT fk_account_role FOREIGN KEY (role_id) REFERENCES user_roles(role_id),
    CONSTRAINT fk_account_farmer FOREIGN KEY (linked_farmer_id) REFERENCES farmers(farmer_id)
);

-- SEED DATA FOR CONFIG & ROLES
INSERT INTO system_config VALUES ('MAX_LOAN_TO_HARVEST_PCT', '0.50', 'Max loan as % of harvest value', SYSTIMESTAMP, 'SYSTEM');
INSERT INTO system_config VALUES ('PRICE_DEVIATION_THRESHOLD', '0.20', '±20% triggers alert', SYSTIMESTAMP, 'SYSTEM');
INSERT INTO system_config VALUES ('BASE_INTEREST_RATE', '0.08', '8% base rate', SYSTIMESTAMP, 'SYSTEM');
INSERT INTO system_config VALUES ('CREDIT_INCREASE_REPAY', '10', 'Points added on full repayment', SYSTIMESTAMP, 'SYSTEM');
INSERT INTO system_config VALUES ('CREDIT_DECREASE_DEFAULT', '25', 'Points deducted on default', SYSTIMESTAMP, 'SYSTEM');

INSERT INTO user_roles (role_name, description) VALUES ('FARMER', 'Smallholder producer');
INSERT INTO user_roles (role_name, description) VALUES ('MARKET_OFFICER', 'Regional verifier');
INSERT INTO user_roles (role_name, description) VALUES ('SYSTEM_ADMIN', 'Platform administrator');

COMMIT;