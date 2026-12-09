CREATE TABLE roles (
    role_id      NUMBER GENERATED ALWAYS AS IDENTITY CONSTRAINT pk_roles PRIMARY KEY,
    role_name    VARCHAR2(30)  NOT NULL CONSTRAINT uq_role_name UNIQUE,
    description  VARCHAR2(200),
    CONSTRAINT ck_role_name CHECK (role_name IN ('ADMIN','PHARMACY_STAFF','HEALTH_OFFICER','PATIENT'))
);

CREATE TABLE app_users (
    user_id      NUMBER GENERATED ALWAYS AS IDENTITY CONSTRAINT pk_app_users PRIMARY KEY,
    username     VARCHAR2(50)  NOT NULL CONSTRAINT uq_username UNIQUE,
    full_name    VARCHAR2(150) NOT NULL,
    role_id      NUMBER        NOT NULL,
    pharmacy_id  NUMBER,
    status       VARCHAR2(10)  DEFAULT 'ACTIVE' NOT NULL,
    created_at   TIMESTAMP     DEFAULT SYSTIMESTAMP NOT NULL,
    CONSTRAINT fk_user_role     FOREIGN KEY (role_id)     REFERENCES roles (role_id),
    CONSTRAINT fk_user_pharmacy FOREIGN KEY (pharmacy_id) REFERENCES pharmacies (pharmacy_id),
    CONSTRAINT ck_user_status   CHECK (status IN ('ACTIVE','INACTIVE'))
);

CREATE TABLE suppliers (
    supplier_id    NUMBER GENERATED ALWAYS AS IDENTITY CONSTRAINT pk_suppliers PRIMARY KEY,
    supplier_name  VARCHAR2(150) NOT NULL CONSTRAINT uq_supplier_name UNIQUE,
    district       VARCHAR2(80),
    phone          VARCHAR2(30),
    status         VARCHAR2(10)  DEFAULT 'ACTIVE' NOT NULL,
    CONSTRAINT ck_supplier_status CHECK (status IN ('ACTIVE','INACTIVE'))
);

-- Stock per pharmacy and batch. NOTE: no public dataset has real stock levels,
-- so these rows are SIMULATED and flagged is_simulated = 'Y'.
CREATE TABLE inventory (
    inventory_id     NUMBER GENERATED ALWAYS AS IDENTITY CONSTRAINT pk_inventory PRIMARY KEY,
    pharmacy_id      NUMBER        NOT NULL,
    medicine_id      NUMBER        NOT NULL,
    batch_no         VARCHAR2(30)  NOT NULL,
    quantity_on_hand NUMBER        DEFAULT 0 NOT NULL,
    min_level        NUMBER        DEFAULT 10 NOT NULL,
    expiry_date      DATE          NOT NULL,
    stock_status     VARCHAR2(10)  DEFAULT 'AVAILABLE' NOT NULL,
    is_simulated     VARCHAR2(1)   DEFAULT 'Y' NOT NULL,
    last_updated     TIMESTAMP     DEFAULT SYSTIMESTAMP NOT NULL,
    CONSTRAINT fk_inv_pharmacy FOREIGN KEY (pharmacy_id) REFERENCES pharmacies (pharmacy_id),
    CONSTRAINT fk_inv_medicine FOREIGN KEY (medicine_id) REFERENCES medicines (medicine_id),
    CONSTRAINT uq_inv_batch    UNIQUE (pharmacy_id, medicine_id, batch_no),
    CONSTRAINT ck_inv_qty      CHECK (quantity_on_hand >= 0),
    CONSTRAINT ck_inv_min      CHECK (min_level >= 0),
    CONSTRAINT ck_inv_status   CHECK (stock_status IN ('AVAILABLE','LOW','OUT')),
    CONSTRAINT ck_inv_sim      CHECK (is_simulated IN ('Y','N'))
);

CREATE TABLE stock_movements (
    movement_id    NUMBER GENERATED ALWAYS AS IDENTITY CONSTRAINT pk_stock_mv PRIMARY KEY,
    inventory_id   NUMBER        NOT NULL,
    movement_type  VARCHAR2(12)  NOT NULL,
    quantity       NUMBER        NOT NULL,
    moved_at       TIMESTAMP     DEFAULT SYSTIMESTAMP NOT NULL,
    performed_by   NUMBER        NOT NULL,
    note           VARCHAR2(200),
    CONSTRAINT fk_mv_inventory FOREIGN KEY (inventory_id) REFERENCES inventory (inventory_id),
    CONSTRAINT fk_mv_user      FOREIGN KEY (performed_by) REFERENCES app_users (user_id),
    CONSTRAINT ck_mv_type      CHECK (movement_type IN ('RECEIVED','DISPENSED','ADJUSTMENT')),
    CONSTRAINT ck_mv_qty       CHECK (quantity > 0)
);

CREATE TABLE prescriptions (
    prescription_id  NUMBER GENERATED ALWAYS AS IDENTITY CONSTRAINT pk_prescriptions PRIMARY KEY,
    prescription_no  VARCHAR2(30)  NOT NULL CONSTRAINT uq_presc_no UNIQUE,
    medicine_id      NUMBER        NOT NULL,
    patient_ref      VARCHAR2(50)  NOT NULL,
    prescriber_name  VARCHAR2(150) NOT NULL,
    issued_date      DATE          NOT NULL,
    status           VARCHAR2(10)  DEFAULT 'VALID' NOT NULL,
    CONSTRAINT fk_presc_medicine FOREIGN KEY (medicine_id) REFERENCES medicines (medicine_id),
    CONSTRAINT ck_presc_status   CHECK (status IN ('VALID','USED','EXPIRED'))
);

CREATE TABLE reorders (
    reorder_id     NUMBER GENERATED ALWAYS AS IDENTITY CONSTRAINT pk_reorders PRIMARY KEY,
    pharmacy_id    NUMBER        NOT NULL,
    medicine_id    NUMBER        NOT NULL,
    supplier_id    NUMBER,
    qty_requested  NUMBER        NOT NULL,
    status         VARCHAR2(12)  DEFAULT 'PENDING' NOT NULL,
    reason         VARCHAR2(200),
    requested_at   TIMESTAMP     DEFAULT SYSTIMESTAMP NOT NULL,
    CONSTRAINT fk_reo_pharmacy FOREIGN KEY (pharmacy_id) REFERENCES pharmacies (pharmacy_id),
    CONSTRAINT fk_reo_medicine FOREIGN KEY (medicine_id) REFERENCES medicines (medicine_id),
    CONSTRAINT fk_reo_supplier FOREIGN KEY (supplier_id) REFERENCES suppliers (supplier_id),
    CONSTRAINT ck_reo_qty      CHECK (qty_requested > 0),
    CONSTRAINT ck_reo_status   CHECK (status IN ('PENDING','ORDERED','RECEIVED','CANCELLED'))
);

CREATE TABLE audit_history (
    audit_id     NUMBER GENERATED ALWAYS AS IDENTITY CONSTRAINT pk_audit PRIMARY KEY,
    table_name   VARCHAR2(30)  NOT NULL,
    record_key   VARCHAR2(100),
    action       VARCHAR2(10)  NOT NULL,
    old_value    VARCHAR2(1000),
    new_value    VARCHAR2(1000),
    changed_by   VARCHAR2(50)  DEFAULT USER NOT NULL,
    changed_at   TIMESTAMP     DEFAULT SYSTIMESTAMP NOT NULL,
    CONSTRAINT ck_audit_action CHECK (action IN ('INSERT','UPDATE','DELETE','BLOCKED'))
);

SELECT table_name FROM user_tables ORDER BY 1;