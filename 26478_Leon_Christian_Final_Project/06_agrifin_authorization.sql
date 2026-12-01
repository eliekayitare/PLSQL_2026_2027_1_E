-- ============================================================================
-- PHASE 5: Application role authorization
-- Run after the production and ETL tables exist, before compiling packages and
-- triggers that use the benchmark table.
-- Database accounts must be provisioned and mapped in USER_ACCOUNTS by the
-- schema owner or DBA; this script does not create database users or grant
-- direct table access.
-- ============================================================================

ALTER TABLE harvests MODIFY status DEFAULT 'PENDING';
ALTER TABLE loans MODIFY status DEFAULT 'APPLICATION';

DECLARE
    v_nullable user_tab_columns.nullable%TYPE;
BEGIN
    SELECT nullable
    INTO v_nullable
    FROM user_tab_columns
    WHERE table_name = 'HARVESTS'
      AND column_name = 'STATUS';

    IF v_nullable = 'Y' THEN
        EXECUTE IMMEDIATE 'ALTER TABLE harvests MODIFY status NOT NULL';
    END IF;

    SELECT nullable
    INTO v_nullable
    FROM user_tab_columns
    WHERE table_name = 'LOANS'
      AND column_name = 'STATUS';

    IF v_nullable = 'Y' THEN
        EXECUTE IMMEDIATE 'ALTER TABLE loans MODIFY status NOT NULL';
    END IF;
END;
/

DECLARE
    v_table_count PLS_INTEGER;
BEGIN
    SELECT COUNT(*)
    INTO v_table_count
    FROM user_tables
    WHERE table_name = 'MARKET_PRICE_BENCHMARKS';

    IF v_table_count = 0 THEN
        EXECUTE IMMEDIATE q'~
            CREATE TABLE market_price_benchmarks (
                benchmark_id NUMBER GENERATED ALWAYS AS IDENTITY,
                market_id NUMBER NOT NULL,
                commodity_id NUMBER NOT NULL,
                benchmark_date DATE NOT NULL,
                price_rwf NUMBER(10,2) NOT NULL CHECK (price_rwf > 0),
                recorded_by VARCHAR2(50) NOT NULL,
                created_at TIMESTAMP DEFAULT SYSTIMESTAMP,
                CONSTRAINT pk_market_price_benchmarks PRIMARY KEY (benchmark_id),
                CONSTRAINT uq_market_daily_benchmark
                    UNIQUE (market_id, commodity_id, benchmark_date),
                CONSTRAINT fk_benchmark_market FOREIGN KEY (market_id)
                    REFERENCES markets(market_id),
                CONSTRAINT fk_benchmark_commodity FOREIGN KEY (commodity_id)
                    REFERENCES commodities(commodity_id)
            )
        ~';
    END IF;
END;
/

ALTER TABLE price_deviation_alerts MODIFY resolution DEFAULT 'PENDING';

DECLARE
    v_nullable user_tab_columns.nullable%TYPE;
BEGIN
    SELECT nullable
    INTO v_nullable
    FROM user_tab_columns
    WHERE table_name = 'PRICE_DEVIATION_ALERTS'
      AND column_name = 'RESOLUTION';

    IF v_nullable = 'Y' THEN
        EXECUTE IMMEDIATE 'ALTER TABLE price_deviation_alerts MODIFY resolution NOT NULL';
    END IF;
END;
/

DECLARE
    v_old_column_count PLS_INTEGER;
    v_new_column_count PLS_INTEGER;
BEGIN
    SELECT COUNT(*)
    INTO v_old_column_count
    FROM user_tab_columns
    WHERE table_name = 'PRICE_DEVIATION_ALERTS'
      AND column_name = 'WFP_AVG_PRICE';

    SELECT COUNT(*)
    INTO v_new_column_count
    FROM user_tab_columns
    WHERE table_name = 'PRICE_DEVIATION_ALERTS'
      AND column_name = 'BENCHMARK_PRICE';

    IF v_old_column_count = 1 AND v_new_column_count = 0 THEN
        EXECUTE IMMEDIATE
            'ALTER TABLE price_deviation_alerts RENAME COLUMN wfp_avg_price TO benchmark_price';
    ELSIF v_old_column_count = 1 AND v_new_column_count = 1 THEN
        RAISE_APPLICATION_ERROR(
            -20006,
            'Both legacy and replacement benchmark columns exist; reconcile them before deployment.'
        );
    END IF;
END;
/

DECLARE
    v_constraint_name user_constraints.constraint_name%TYPE;
BEGIN
    BEGIN
        SELECT constraint_name
        INTO v_constraint_name
        FROM user_constraints
        WHERE table_name = 'LOANS'
          AND constraint_type = 'C'
          AND UPPER(search_condition_vc) LIKE '%STATUS%IN%APPLICATION%';

        EXECUTE IMMEDIATE
            'ALTER TABLE loans DROP CONSTRAINT ' || v_constraint_name;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            NULL;
    END;
END;
/

ALTER TABLE loans ADD CONSTRAINT ck_loans_status CHECK (
    status IN ('APPLICATION','APPROVED','REJECTED','DISBURSED','REPAYING','CLOSED','DEFAULTED')
);

CREATE OR REPLACE PACKAGE agrifin_auth_pkg IS
    FUNCTION current_role RETURN user_roles.role_name%TYPE;
    FUNCTION current_farmer_id RETURN user_accounts.linked_farmer_id%TYPE;
    PROCEDURE require_role(p_role_name IN user_roles.role_name%TYPE);
END agrifin_auth_pkg;
/

CREATE OR REPLACE PACKAGE BODY agrifin_auth_pkg IS
    PROCEDURE get_current_account(
        p_role_name OUT user_roles.role_name%TYPE,
        p_farmer_id OUT user_accounts.linked_farmer_id%TYPE
    ) IS
    BEGIN
        SELECT r.role_name, a.linked_farmer_id
        INTO p_role_name, p_farmer_id
        FROM user_accounts a
        JOIN user_roles r ON r.role_id = a.role_id
        WHERE a.username = SYS_CONTEXT('USERENV', 'SESSION_USER')
          AND a.is_active = 'Y';
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(
                agrifin_constants_pkg.e_unauthorized_action,
                'No active AgriFin role is mapped to the current database account.'
            );
    END get_current_account;

    FUNCTION current_role RETURN user_roles.role_name%TYPE IS
        v_role_name user_roles.role_name%TYPE;
        v_farmer_id user_accounts.linked_farmer_id%TYPE;
    BEGIN
        get_current_account(v_role_name, v_farmer_id);
        RETURN v_role_name;
    END current_role;

    FUNCTION current_farmer_id RETURN user_accounts.linked_farmer_id%TYPE IS
        v_role_name user_roles.role_name%TYPE;
        v_farmer_id user_accounts.linked_farmer_id%TYPE;
    BEGIN
        get_current_account(v_role_name, v_farmer_id);

        IF v_role_name <> 'FARMER' OR v_farmer_id IS NULL THEN
            RAISE_APPLICATION_ERROR(
                agrifin_constants_pkg.e_unauthorized_action,
                'The current account is not linked to a farmer.'
            );
        END IF;

        RETURN v_farmer_id;
    END current_farmer_id;

    PROCEDURE require_role(p_role_name IN user_roles.role_name%TYPE) IS
        v_role_name user_roles.role_name%TYPE;
        v_farmer_id user_accounts.linked_farmer_id%TYPE;
    BEGIN
        get_current_account(v_role_name, v_farmer_id);

        IF v_role_name <> UPPER(p_role_name) THEN
            RAISE_APPLICATION_ERROR(
                agrifin_constants_pkg.e_unauthorized_action,
                'This action requires the ' || UPPER(p_role_name) || ' role.'
            );
        END IF;
    END require_role;
END agrifin_auth_pkg;
/

CREATE OR REPLACE TRIGGER trg_auth_harvests
BEFORE INSERT OR UPDATE OR DELETE ON harvests
FOR EACH ROW
DECLARE
    v_role_name  user_roles.role_name%TYPE;
    v_farmer_id  user_accounts.linked_farmer_id%TYPE;
    v_unresolved_alerts PLS_INTEGER;
BEGIN
    v_role_name := agrifin_auth_pkg.current_role;

    IF v_role_name = 'SYSTEM_ADMIN' THEN
        NULL;
    ELSIF INSERTING AND v_role_name = 'FARMER' THEN
        v_farmer_id := agrifin_auth_pkg.current_farmer_id;
        IF :NEW.farmer_id <> v_farmer_id
           OR :NEW.status IS NULL
           OR :NEW.status <> 'PENDING' THEN
            RAISE_APPLICATION_ERROR(
                agrifin_constants_pkg.e_unauthorized_action,
                'Farmers may submit only their own pending harvests.'
            );
        END IF;
    ELSIF UPDATING AND v_role_name = 'MARKET_OFFICER' THEN
        IF :OLD.status = 'PENDING'
           AND :NEW.status IN ('VERIFIED', 'REJECTED')
           AND :NEW.harvest_id = :OLD.harvest_id
           AND :NEW.farmer_id = :OLD.farmer_id
           AND :NEW.market_id = :OLD.market_id
           AND :NEW.commodity_id = :OLD.commodity_id
           AND :NEW.quantity_kg = :OLD.quantity_kg
           AND :NEW.price_per_kg = :OLD.price_per_kg
           AND :NEW.harvest_date = :OLD.harvest_date
           AND :NEW.season_year = :OLD.season_year
           AND (:NEW.created_at = :OLD.created_at
                OR (:NEW.created_at IS NULL AND :OLD.created_at IS NULL)) THEN
            IF :NEW.status = 'VERIFIED' THEN
                SELECT COUNT(*)
                INTO v_unresolved_alerts
                FROM price_deviation_alerts
                WHERE harvest_id = :OLD.harvest_id
                  AND resolution <> 'APPROVED_EXCEPTION';

                IF v_unresolved_alerts > 0 THEN
                    RAISE_APPLICATION_ERROR(
                        agrifin_constants_pkg.e_unauthorized_action,
                        'A harvest with a price-deviation alert requires an approved exception before verification.'
                    );
                END IF;
            END IF;
        ELSE
            RAISE_APPLICATION_ERROR(
                agrifin_constants_pkg.e_unauthorized_action,
                'Market officers may only verify or reject pending harvests.'
            );
        END IF;
    ELSE
        RAISE_APPLICATION_ERROR(
            agrifin_constants_pkg.e_unauthorized_action,
            'Farmers may submit their own pending harvests; market officers may only verify them.'
        );
    END IF;
END trg_auth_harvests;
/

CREATE OR REPLACE TRIGGER trg_auth_loans
BEFORE INSERT OR UPDATE OR DELETE ON loans
FOR EACH ROW
DECLARE
    v_role_name user_roles.role_name%TYPE;
    v_farmer_id user_accounts.linked_farmer_id%TYPE;
BEGIN
    v_role_name := agrifin_auth_pkg.current_role;

    IF v_role_name = 'SYSTEM_ADMIN' THEN
        NULL;
    ELSIF INSERTING AND v_role_name = 'FARMER' THEN
        v_farmer_id := agrifin_auth_pkg.current_farmer_id;
        IF :NEW.farmer_id = v_farmer_id
           AND :NEW.status = 'APPLICATION'
           AND :NEW.amount_approved IS NULL
           AND :NEW.approved_at IS NULL
           AND :NEW.disbursed_at IS NULL
           AND :NEW.closed_at IS NULL THEN
            NULL;
        ELSE
            RAISE_APPLICATION_ERROR(
                agrifin_constants_pkg.e_unauthorized_action,
                'Farmers may apply only for themselves.'
            );
        END IF;
    ELSIF UPDATING AND v_role_name = 'MARKET_OFFICER' THEN
        IF :OLD.status = 'APPLICATION'
           AND :NEW.status IN ('APPROVED', 'REJECTED')
           AND :NEW.farmer_id = :OLD.farmer_id
           AND :NEW.harvest_id = :OLD.harvest_id
           AND :NEW.amount_requested = :OLD.amount_requested
           AND :NEW.interest_rate = :OLD.interest_rate
           AND :NEW.term_months = :OLD.term_months
           AND (:NEW.disbursed_at = :OLD.disbursed_at
                OR (:NEW.disbursed_at IS NULL AND :OLD.disbursed_at IS NULL))
           AND (:NEW.closed_at = :OLD.closed_at
                OR (:NEW.closed_at IS NULL AND :OLD.closed_at IS NULL))
           AND (:NEW.applied_at = :OLD.applied_at
                OR (:NEW.applied_at IS NULL AND :OLD.applied_at IS NULL)) THEN
            IF :NEW.status = 'APPROVED'
               AND :NEW.amount_approved > 0
               AND :NEW.amount_approved <= :NEW.amount_requested
               AND :NEW.approved_at IS NOT NULL THEN
                NULL;
            ELSIF :NEW.status = 'REJECTED'
               AND :NEW.amount_approved IS NULL
               AND :NEW.approved_at IS NULL THEN
                NULL;
            ELSE
                RAISE_APPLICATION_ERROR(
                    agrifin_constants_pkg.e_unauthorized_action,
                    'Approval requires a valid approved amount and timestamp; rejection must not approve funds.'
                );
            END IF;
        ELSE
            RAISE_APPLICATION_ERROR(
                agrifin_constants_pkg.e_unauthorized_action,
                'Market officers may only approve or reject unchanged applications.'
            );
        END IF;
    ELSE
        RAISE_APPLICATION_ERROR(
            agrifin_constants_pkg.e_unauthorized_action,
            'Farmers may apply for their own loans; market officers may approve or reject applications.'
        );
    END IF;
END trg_auth_loans;
/

CREATE OR REPLACE TRIGGER trg_auth_repayments
BEFORE INSERT OR UPDATE OR DELETE ON repayments
FOR EACH ROW
DECLARE
    v_role_name user_roles.role_name%TYPE;
BEGIN
    v_role_name := agrifin_auth_pkg.current_role;

    IF v_role_name = 'SYSTEM_ADMIN' THEN
        IF INSERTING THEN
            :NEW.recorded_by := SYS_CONTEXT('USERENV', 'SESSION_USER');
        END IF;
    ELSIF INSERTING AND v_role_name = 'MARKET_OFFICER' THEN
        :NEW.recorded_by := SYS_CONTEXT('USERENV', 'SESSION_USER');
    ELSE
        RAISE_APPLICATION_ERROR(
            agrifin_constants_pkg.e_unauthorized_action,
            'Only market officers may record repayments; only system administrators may edit or delete them.'
        );
    END IF;
END trg_auth_repayments;
/

CREATE OR REPLACE TRIGGER trg_auth_system_config
BEFORE INSERT OR UPDATE OR DELETE ON system_config
BEGIN
    agrifin_auth_pkg.require_role('SYSTEM_ADMIN');
END trg_auth_system_config;
/

CREATE OR REPLACE TRIGGER trg_auth_user_accounts
BEFORE INSERT OR UPDATE OR DELETE ON user_accounts
BEGIN
    IF SYS_CONTEXT('USERENV', 'SESSION_USER') =
       SYS_CONTEXT('USERENV', 'CURRENT_SCHEMA') THEN
        NULL;
    ELSE
        agrifin_auth_pkg.require_role('SYSTEM_ADMIN');
    END IF;
END trg_auth_user_accounts;
/

CREATE OR REPLACE TRIGGER trg_auth_market_price_benchmarks
BEFORE INSERT OR UPDATE OR DELETE ON market_price_benchmarks
FOR EACH ROW
DECLARE
    v_role_name user_roles.role_name%TYPE;
BEGIN
    v_role_name := agrifin_auth_pkg.current_role;

    IF v_role_name = 'SYSTEM_ADMIN' THEN
        IF INSERTING OR UPDATING THEN
            :NEW.recorded_by := SYS_CONTEXT('USERENV', 'SESSION_USER');
        END IF;
    ELSIF v_role_name = 'MARKET_OFFICER' AND INSERTING THEN
        IF :NEW.benchmark_date <> TRUNC(SYSDATE) THEN
            RAISE_APPLICATION_ERROR(
                agrifin_constants_pkg.e_unauthorized_action,
                'Market officers may enter only today''s benchmark.'
            );
        END IF;
        :NEW.recorded_by := SYS_CONTEXT('USERENV', 'SESSION_USER');
    ELSIF v_role_name = 'MARKET_OFFICER' AND UPDATING THEN
        IF :OLD.benchmark_date <> TRUNC(SYSDATE)
           OR :NEW.benchmark_id <> :OLD.benchmark_id
           OR :NEW.market_id <> :OLD.market_id
           OR :NEW.commodity_id <> :OLD.commodity_id
           OR :NEW.benchmark_date <> :OLD.benchmark_date
           OR (:NEW.created_at IS NULL AND :OLD.created_at IS NOT NULL)
           OR (:NEW.created_at IS NOT NULL AND :OLD.created_at IS NULL)
           OR (:NEW.created_at IS NOT NULL
               AND :OLD.created_at IS NOT NULL
               AND :NEW.created_at <> :OLD.created_at) THEN
            RAISE_APPLICATION_ERROR(
                agrifin_constants_pkg.e_unauthorized_action,
                'Market officers may correct only today''s benchmark price.'
            );
        END IF;
        :NEW.recorded_by := SYS_CONTEXT('USERENV', 'SESSION_USER');
    ELSE
        RAISE_APPLICATION_ERROR(
            agrifin_constants_pkg.e_unauthorized_action,
            'Only market officers may enter daily benchmarks; only administrators may edit or delete them.'
        );
    END IF;
END trg_auth_market_price_benchmarks;
/

CREATE OR REPLACE TRIGGER trg_auth_price_deviation_alerts
BEFORE UPDATE OR DELETE ON price_deviation_alerts
FOR EACH ROW
DECLARE
    v_role_name user_roles.role_name%TYPE;
BEGIN
    v_role_name := agrifin_auth_pkg.current_role;

    IF v_role_name = 'SYSTEM_ADMIN' THEN
        NULL;
    ELSIF UPDATING
       AND v_role_name = 'MARKET_OFFICER'
       AND :OLD.resolution = 'PENDING'
       AND :NEW.resolution IN ('APPROVED_EXCEPTION', 'REJECTED')
       AND :NEW.alert_id = :OLD.alert_id
       AND :NEW.harvest_id = :OLD.harvest_id
       AND :NEW.submitted_price = :OLD.submitted_price
       AND :NEW.benchmark_price = :OLD.benchmark_price
       AND :NEW.deviation_pct = :OLD.deviation_pct
       AND (:NEW.created_at = :OLD.created_at
            OR (:NEW.created_at IS NULL AND :OLD.created_at IS NULL)) THEN
        :NEW.reviewed_by := SYS_CONTEXT('USERENV', 'SESSION_USER');
        :NEW.reviewed_at := SYSTIMESTAMP;
    ELSE
        RAISE_APPLICATION_ERROR(
            agrifin_constants_pkg.e_unauthorized_action,
            'Market officers may resolve pending alerts; only administrators may delete or change resolved alerts.'
        );
    END IF;
END trg_auth_price_deviation_alerts;
/

CREATE OR REPLACE VIEW vw_market_prices AS
SELECT market_id,
       market_name,
       district,
       commodity_id,
       commodity_name,
       benchmark_date,
       price_rwf,
       benchmark_source
FROM (
    SELECT m.market_id,
           m.name AS market_name,
           m.district,
           c.commodity_id,
           c.name AS commodity_name,
           b.benchmark_date,
           b.price_rwf,
           'MARKET_OFFICER' AS benchmark_source
    FROM market_price_benchmarks b
    JOIN markets m ON m.market_id = b.market_id
    JOIN commodities c ON c.commodity_id = b.commodity_id
    WHERE m.is_active = 'Y'

    UNION ALL

    SELECT m.market_id,
           m.name AS market_name,
           m.district,
           c.commodity_id,
           c.name AS commodity_name,
           p.price_date AS benchmark_date,
           p.price_rwf,
           'WFP' AS benchmark_source
    FROM clean_wfp_prices p
    JOIN markets m ON m.wfp_market_id = p.market_id
    JOIN commodities c
      ON UPPER(TRIM(c.name)) = UPPER(TRIM(p.commodity))
    WHERE m.is_active = 'Y'
)
WHERE agrifin_auth_pkg.current_role() IN ('FARMER', 'MARKET_OFFICER', 'SYSTEM_ADMIN')
WITH READ ONLY;

CREATE OR REPLACE VIEW vw_farmer_harvests AS
SELECT h.harvest_id,
       h.market_id,
       h.commodity_id,
       h.quantity_kg,
       h.price_per_kg,
       h.harvest_date,
       h.season_year,
       h.status
FROM harvests h
WHERE h.farmer_id = agrifin_auth_pkg.current_farmer_id()
WITH READ ONLY;

CREATE OR REPLACE VIEW vw_farmer_loans AS
SELECT l.loan_id,
       l.harvest_id,
       l.amount_requested,
       l.amount_approved,
       l.interest_rate,
       l.term_months,
       l.status,
       l.applied_at,
       l.approved_at,
       l.disbursed_at,
       l.closed_at
FROM loans l
WHERE l.farmer_id = agrifin_auth_pkg.current_farmer_id()
WITH READ ONLY;

CREATE OR REPLACE VIEW vw_farmer_repayment_history AS
SELECT r.repayment_id,
       r.loan_id,
       r.amount,
       r.payment_date,
       r.payment_method,
       r.created_at
FROM repayments r
JOIN loans l ON l.loan_id = r.loan_id
WHERE l.farmer_id = agrifin_auth_pkg.current_farmer_id()
WITH READ ONLY;

CREATE OR REPLACE VIEW vw_farmer_credit_history AS
SELECT cs.score_id,
       cs.previous_score,
       cs.new_score,
       cs.change_reason,
       cs.event_type,
       cs.event_id,
       cs.scored_at
FROM credit_scores cs
WHERE cs.farmer_id = agrifin_auth_pkg.current_farmer_id()
WITH READ ONLY;

CREATE OR REPLACE VIEW vw_pending_harvest_review AS
SELECT h.harvest_id,
       h.farmer_id,
       f.full_name AS farmer_name,
       h.market_id,
       m.name AS market_name,
       h.commodity_id,
       c.name AS commodity_name,
       h.quantity_kg,
       h.price_per_kg,
       h.harvest_date
FROM harvests h
JOIN farmers f ON f.farmer_id = h.farmer_id
JOIN markets m ON m.market_id = h.market_id
JOIN commodities c ON c.commodity_id = h.commodity_id
WHERE h.status = 'PENDING'
  AND agrifin_auth_pkg.current_role() IN ('MARKET_OFFICER', 'SYSTEM_ADMIN')
WITH READ ONLY;

CREATE OR REPLACE VIEW vw_pending_loan_review AS
SELECT l.loan_id,
       l.farmer_id,
       f.full_name AS farmer_name,
       l.harvest_id,
       l.amount_requested,
       l.interest_rate,
       l.term_months,
       l.applied_at
FROM loans l
JOIN farmers f ON f.farmer_id = l.farmer_id
WHERE l.status = 'APPLICATION'
  AND agrifin_auth_pkg.current_role() IN ('MARKET_OFFICER', 'SYSTEM_ADMIN')
WITH READ ONLY;

CREATE OR REPLACE VIEW vw_price_deviation_review AS
SELECT a.alert_id,
       a.harvest_id,
       f.full_name AS farmer_name,
       a.submitted_price,
       a.benchmark_price,
       a.deviation_pct,
       a.resolution,
       a.created_at
FROM price_deviation_alerts a
JOIN harvests h ON h.harvest_id = a.harvest_id
JOIN farmers f ON f.farmer_id = h.farmer_id
WHERE a.resolution = 'PENDING'
  AND agrifin_auth_pkg.current_role() IN ('MARKET_OFFICER', 'SYSTEM_ADMIN')
WITH READ ONLY;

CREATE OR REPLACE VIEW vw_officer_daily_benchmarks AS
SELECT b.benchmark_id,
       b.market_id,
       m.name AS market_name,
       b.commodity_id,
       c.name AS commodity_name,
       b.benchmark_date,
       b.price_rwf,
       b.recorded_by,
       b.created_at
FROM market_price_benchmarks b
JOIN markets m ON m.market_id = b.market_id
JOIN commodities c ON c.commodity_id = b.commodity_id
WHERE agrifin_auth_pkg.current_role() IN ('MARKET_OFFICER', 'SYSTEM_ADMIN')
WITH READ ONLY;

CREATE OR REPLACE VIEW vw_transaction_audit AS
SELECT audit_id,
       table_name,
       record_id,
       action,
       old_values,
       new_values,
       changed_by,
       changed_at
FROM transaction_audit
WHERE agrifin_auth_pkg.current_role() = 'SYSTEM_ADMIN'
WITH READ ONLY;

CREATE OR REPLACE VIEW vw_district_credit_report AS
SELECT f.district,
       COUNT(DISTINCT f.farmer_id) AS farmer_count,
       COUNT(l.loan_id) AS loan_count,
       SUM(CASE WHEN l.status = 'DEFAULTED' THEN 1 ELSE 0 END) AS defaulted_loan_count,
       SUM(NVL(l.amount_approved, 0)) AS total_approved_amount
FROM farmers f
LEFT JOIN loans l ON l.farmer_id = f.farmer_id
WHERE agrifin_auth_pkg.current_role() = 'SYSTEM_ADMIN'
GROUP BY f.district
WITH READ ONLY;
