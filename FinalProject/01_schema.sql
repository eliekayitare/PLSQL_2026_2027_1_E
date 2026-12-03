-- ==========================================
-- FILE: 01_schema.sql
-- PROJECT: Rwanda Import Tariff Tracker
-- ==========================================
SET SERVEROUTPUT ON

-- 1. Users (Admins, Analysts, Traders)
CREATE TABLE users (
    user_id NUMBER PRIMARY KEY,
    username VARCHAR2(50) UNIQUE NOT NULL,
    role VARCHAR2(20) CHECK (role IN ('Trader', 'Analyst', 'Admin')),
    is_active CHAR(1) DEFAULT 'Y' CHECK (is_active IN ('Y', 'N'))
);

-- 2. Products (Categories and Codes)
CREATE TABLE products (
    product_code VARCHAR2(20) PRIMARY KEY,
    product_name VARCHAR2(200),
    category VARCHAR2(100)
);

-- 3. Partner Countries
CREATE TABLE partners (
    partner_code VARCHAR2(10) PRIMARY KEY,
    partner_name VARCHAR2(100)
);

-- 4. Staging Table (Where the raw CSV goes first)
CREATE TABLE staging_tariffs (
    raw_year VARCHAR2(10),
    raw_partner VARCHAR2(100),
    raw_product_code VARCHAR2(50),
    raw_mfn_rate VARCHAR2(20),
    raw_applied_rate VARCHAR2(20)
);

-- 5. Tariffs (The Clean Main Data)
CREATE TABLE tariffs (
    tariff_id NUMBER PRIMARY KEY,
    year NUMBER(4),
    partner_code VARCHAR2(10),
    product_code VARCHAR2(20),
    mfn_rate NUMBER(5,2),
    applied_rate NUMBER(5,2),
    CONSTRAINT fk_tariff_partner FOREIGN KEY (partner_code) REFERENCES partners(partner_code),
    CONSTRAINT fk_tariff_product FOREIGN KEY (product_code) REFERENCES products(product_code)
);

-- 6. Tariff Errors (Rejected Data)
CREATE TABLE tariff_errors (
    error_id NUMBER PRIMARY KEY,
    year NUMBER(4),
    partner_code VARCHAR2(10),
    product_code VARCHAR2(20),
    mfn_rate VARCHAR2(20),
    applied_rate VARCHAR2(20),
    error_reason VARCHAR2(255)
);

-- 7. Alerts (Triggered automatically)
CREATE TABLE alerts (
    alert_id NUMBER PRIMARY KEY,
    tariff_id NUMBER,
    alert_message VARCHAR2(255),
    alert_date DATE DEFAULT SYSDATE,
    CONSTRAINT fk_alert_tariff FOREIGN KEY (tariff_id) REFERENCES tariffs(tariff_id)
);

-- 8. Trader Categories (Business Rule 3 - traders only see their categories)
CREATE TABLE trader_categories (
    trader_id NUMBER,
    category VARCHAR2(100),
    PRIMARY KEY (trader_id, category),
    CONSTRAINT fk_tc_user FOREIGN KEY (trader_id) REFERENCES users(user_id)
);

-- 9. History Log (Business Rule 7)
CREATE TABLE history_log (
    log_id NUMBER PRIMARY KEY,
    action_type VARCHAR2(50),
    performed_by VARCHAR2(50),
    action_details VARCHAR2(400),
    action_date TIMESTAMP DEFAULT SYSTIMESTAMP
);

-- 10. Predictions (For the final prediction requirement)
CREATE TABLE predictions (
    prediction_id NUMBER PRIMARY KEY,
    product_code VARCHAR2(20),
    prediction_year NUMBER(4),
    moving_avg_rate NUMBER(5,2),
    linear_trend_rate NUMBER(5,2),
    generated_date DATE DEFAULT SYSDATE,
    CONSTRAINT fk_pred_product FOREIGN KEY (product_code) REFERENCES products(product_code)
);

-- Sequences
CREATE SEQUENCE seq_user START WITH 1;
CREATE SEQUENCE seq_tariff START WITH 1;
CREATE SEQUENCE seq_error START WITH 1;
CREATE SEQUENCE seq_alert START WITH 1;
CREATE SEQUENCE seq_log START WITH 1;
CREATE SEQUENCE seq_pred START WITH 1;

-- Insert dummy users for testing
INSERT INTO users VALUES (seq_user.NEXTVAL, 'admin_linda', 'Admin', 'Y');
INSERT INTO users VALUES (seq_user.NEXTVAL, 'analyst_bob', 'Analyst', 'Y');
INSERT INTO users VALUES (seq_user.NEXTVAL, 'trader_john', 'Trader', 'Y');

COMMIT;