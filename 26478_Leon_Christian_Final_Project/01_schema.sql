-- ============================================================================
-- PHASE 1: AgriFin Simple Schema (8 Core Tables)
-- Student: Abumukiza Leon Christian | ID: 26478
-- Branch: 26478_Abumukiza_Leon_Christian_project
-- ============================================================================

-- 1. FARMERS
CREATE TABLE farmers (
    farmer_id       NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    national_id     VARCHAR2(20) NOT NULL UNIQUE,
    full_name       VARCHAR2(150) NOT NULL,
    phone           VARCHAR2(15) NOT NULL,
    district        VARCHAR2(50) NOT NULL,
    status          VARCHAR2(20) DEFAULT 'ACTIVE' CHECK (status IN ('ACTIVE','INACTIVE')),
    credit_score    NUMBER(3,0) DEFAULT 50 CHECK (credit_score BETWEEN 0 AND 100),
    registered_at   TIMESTAMP DEFAULT SYSTIMESTAMP
);

-- 2. HARVESTS
CREATE TABLE harvests (
    harvest_id      NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    farmer_id       NUMBER NOT NULL REFERENCES farmers(farmer_id),
    market_name     VARCHAR2(100) NOT NULL,
    commodity       VARCHAR2(100) NOT NULL,
    quantity_kg     NUMBER(10,2) NOT NULL CHECK (quantity_kg > 0),
    price_per_kg    NUMBER(10,2) NOT NULL CHECK (price_per_kg > 0),
    harvest_date    DATE NOT NULL,
    status          VARCHAR2(20) DEFAULT 'PENDING' CHECK (status IN ('PENDING','VERIFIED','REJECTED'))
);

-- 3. LOANS
CREATE TABLE loans (
    loan_id         NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    farmer_id       NUMBER NOT NULL REFERENCES farmers(farmer_id),
    harvest_id      NUMBER NOT NULL REFERENCES harvests(harvest_id),
    amount_requested NUMBER(12,2) NOT NULL CHECK (amount_requested > 0),
    amount_approved NUMBER(12,2),
    interest_rate   NUMBER(5,4) NOT NULL CHECK (interest_rate BETWEEN 0 AND 0.15),
    term_months     NUMBER(3) NOT NULL CHECK (term_months BETWEEN 1 AND 24),
    status          VARCHAR2(20) DEFAULT 'APPLICATION' CHECK (status IN ('APPLICATION','APPROVED','REJECTED','CLOSED','DEFAULTED')),
    applied_at      TIMESTAMP DEFAULT SYSTIMESTAMP
);

-- 4. REPAYMENTS
CREATE TABLE repayments (
    repayment_id    NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    loan_id         NUMBER NOT NULL REFERENCES loans(loan_id),
    amount          NUMBER(12,2) NOT NULL CHECK (amount > 0),
    payment_date    DATE NOT NULL,
    payment_method  VARCHAR2(30) NOT NULL CHECK (payment_method IN ('MOBILE_MONEY','CASH')),
    recorded_by     VARCHAR2(50) NOT NULL
);

-- 5. TRANSACTION_AUDIT
CREATE TABLE transaction_audit (
    audit_id        NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    table_name      VARCHAR2(50) NOT NULL,
    record_id       NUMBER NOT NULL,
    action          VARCHAR2(10) NOT NULL CHECK (action IN ('INSERT','UPDATE','DELETE')),
    old_values      CLOB,
    new_values      CLOB,
    changed_by      VARCHAR2(50) NOT NULL,
    changed_at      TIMESTAMP DEFAULT SYSTIMESTAMP
);

-- 6. CREDIT_SCORES
CREATE TABLE credit_scores (
    score_id        NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    farmer_id       NUMBER NOT NULL REFERENCES farmers(farmer_id),
    previous_score  NUMBER(3,0) NOT NULL,
    new_score       NUMBER(3,0) NOT NULL CHECK (new_score BETWEEN 0 AND 100),
    change_reason   VARCHAR2(200) NOT NULL,
    event_type      VARCHAR2(30) NOT NULL CHECK (event_type IN ('REPAYMENT','DEFAULT')),
    event_id        NUMBER,
    scored_at       TIMESTAMP DEFAULT SYSTIMESTAMP
);

-- 7. PRICE_DEVIATION_ALERTS
CREATE TABLE price_deviation_alerts (
    alert_id        NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    harvest_id      NUMBER NOT NULL REFERENCES harvests(harvest_id),
    submitted_price NUMBER(10,2) NOT NULL,
    wfp_avg_price   NUMBER(10,2) NOT NULL,
    deviation_pct   NUMBER(5,2) NOT NULL,
    resolution      VARCHAR2(30) DEFAULT 'PENDING' CHECK (resolution IN ('PENDING','APPROVED','REJECTED'))
);

-- 8. SYSTEM_CONFIG
CREATE TABLE system_config (
    param_name      VARCHAR2(50) PRIMARY KEY,
    param_value     VARCHAR2(200) NOT NULL,
    description     VARCHAR2(300)
);

-- SEED DATA
INSERT INTO system_config VALUES ('MAX_LOAN_PCT', '0.50', 'Max loan % of harvest value');
INSERT INTO system_config VALUES ('PRICE_DEV_THRESHOLD', '0.20', 'Price deviation threshold');
INSERT INTO system_config VALUES ('BASE_RATE', '0.08', 'Base interest rate');
INSERT INTO system_config VALUES ('CREDIT_INCREASE', '10', 'Points for repayment');
INSERT INTO system_config VALUES ('CREDIT_DECREASE', '25', 'Points for default');

COMMIT;