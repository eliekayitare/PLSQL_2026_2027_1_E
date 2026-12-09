-- ==========================================
-- 1. DISTRICTS
-- ==========================================
CREATE TABLE districts (
    district_id NUMBER PRIMARY KEY,
    district_name VARCHAR2(50) NOT NULL UNIQUE
);

-- ==========================================
-- 2. ROLES (For user access control)
-- ==========================================
CREATE TABLE roles (
    role_id NUMBER PRIMARY KEY,
    role_name VARCHAR2(20) NOT NULL UNIQUE CHECK (role_name IN ('FARMER', 'OFFICER', 'ADMIN'))
);

-- ==========================================
-- 3. FARMERS (Users)
-- ==========================================
CREATE TABLE farmers (
    farmer_id NUMBER PRIMARY KEY,
    first_name VARCHAR2(50) NOT NULL,
    last_name VARCHAR2(50) NOT NULL,
    national_id VARCHAR2(16) NOT NULL UNIQUE,
    district_id NUMBER,
    role_id NUMBER DEFAULT 1, -- 1 = FARMER
    status VARCHAR2(10) DEFAULT 'Active' CHECK (status IN ('Active', 'Inactive')),
    FOREIGN KEY (district_id) REFERENCES districts(district_id),
    FOREIGN KEY (role_id) REFERENCES roles(role_id)
);

-- ==========================================
-- 4. LAND_PARCELS (To calculate quota)
-- ==========================================
CREATE TABLE land_parcels (
    parcel_id NUMBER PRIMARY KEY,
    farmer_id NUMBER,
    land_size_hectares NUMBER(5,2) NOT NULL CHECK (land_size_hectares > 0),
    crop_type VARCHAR2(50) NOT NULL,
    FOREIGN KEY (farmer_id) REFERENCES farmers(farmer_id)
);

-- ==========================================
-- 5. AGRO_DEALER_HUBS (Local Warehouses)
-- ==========================================
CREATE TABLE agro_dealer_hubs (
    hub_id NUMBER PRIMARY KEY,
    hub_name VARCHAR2(100) NOT NULL,
    district_id NUMBER,
    FOREIGN KEY (district_id) REFERENCES districts(district_id)
);

-- ==========================================
-- 6. OFFICERS (Users)
-- ==========================================
CREATE TABLE officers (
    officer_id NUMBER PRIMARY KEY,
    first_name VARCHAR2(50) NOT NULL,
    last_name VARCHAR2(50) NOT NULL,
    hub_id NUMBER,
    role_id NUMBER DEFAULT 2, -- 2 = OFFICER
    status VARCHAR2(10) DEFAULT 'Active' CHECK (status IN ('Active', 'Inactive')),
    FOREIGN KEY (hub_id) REFERENCES agro_dealer_hubs(hub_id),
    FOREIGN KEY (role_id) REFERENCES roles(role_id)
);

-- ==========================================
-- 7. INPUTS (Seeds & Fertilizers)
-- ==========================================
CREATE TABLE inputs (
    input_id NUMBER PRIMARY KEY,
    input_name VARCHAR2(50) NOT NULL,
    input_type VARCHAR2(20) CHECK (input_type IN ('Seed', 'Fertilizer')),
    unit_cost NUMBER(10,2) NOT NULL CHECK (unit_cost > 0)
);

-- ==========================================
-- 8. INVENTORY (Stock at each hub)
-- ==========================================
CREATE TABLE inventory (
    inventory_id NUMBER PRIMARY KEY,
    hub_id NUMBER,
    input_id NUMBER,
    stock_quantity NUMBER DEFAULT 0 CHECK (stock_quantity >= 0),
    FOREIGN KEY (hub_id) REFERENCES agro_dealer_hubs(hub_id),
    FOREIGN KEY (input_id) REFERENCES inputs(input_id),
    UNIQUE(hub_id, input_id)
);

-- ==========================================
-- 9. DISTRIBUTIONS (The main transaction)
-- ==========================================
CREATE TABLE distributions (
    distribution_id NUMBER PRIMARY KEY,
    farmer_id NUMBER,
    officer_id NUMBER,
    input_id NUMBER,
    quantity_given NUMBER NOT NULL CHECK (quantity_given > 0),
    distribution_date DATE DEFAULT SYSDATE,
    FOREIGN KEY (farmer_id) REFERENCES farmers(farmer_id),
    FOREIGN KEY (officer_id) REFERENCES officers(officer_id),
    FOREIGN KEY (input_id) REFERENCES inputs(input_id)
);

-- ==========================================
-- 10. AUDIT_LOG (Tamper-proof tracking)
-- ==========================================
CREATE TABLE audit_log (
    log_id NUMBER PRIMARY KEY,
    table_name VARCHAR2(50),
    action_performed VARCHAR2(20),
    record_id NUMBER,
    old_value VARCHAR2(200),
    new_value VARCHAR2(200),
    changed_by VARCHAR2(50) DEFAULT USER,
    change_date DATE DEFAULT SYSDATE
);

-- ==========================================
-- 11. ALERTS (For low stock warnings)
-- ==========================================
CREATE TABLE alerts (
    alert_id NUMBER PRIMARY KEY,
    hub_id NUMBER,
    input_id NUMBER,
    alert_message VARCHAR2(200),
    alert_date DATE DEFAULT SYSDATE,
    status VARCHAR2(20) DEFAULT 'UNRESOLVED',
    FOREIGN KEY (hub_id) REFERENCES agro_dealer_hubs(hub_id),
    FOREIGN KEY (input_id) REFERENCES inputs(input_id)
);

-- ==========================================
-- Create Sequences for Auto-Incrementing IDs
-- ==========================================
CREATE SEQUENCE seq_farmer START WITH 1 INCREMENT BY 1;
CREATE SEQUENCE seq_parcel START WITH 1 INCREMENT BY 1;
CREATE SEQUENCE seq_distribution START WITH 1 INCREMENT BY 1;
CREATE SEQUENCE seq_audit START WITH 1 INCREMENT BY 1;
CREATE SEQUENCE seq_alert START WITH 1 INCREMENT BY 1;