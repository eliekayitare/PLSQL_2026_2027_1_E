CREATE OR REPLACE TRIGGER trg_validate_harvest_price
BEFORE INSERT OR UPDATE OF
    listing_price,
    wfp_benchmark_price,
    commodity_id,
    harvest_date
ON harvests
FOR EACH ROW
BEGIN
    agrifin_utils_pkg.validate_harvest_price(
        :NEW.listing_price,
        :NEW.wfp_benchmark_price,
        :NEW.commodity_id,
        :NEW.farmer_id,
        :NEW.season_code
    );
END;
/

CREATE OR REPLACE TRIGGER trg_harvest_deviation_log_immutable
BEFORE UPDATE OR DELETE ON harvest_price_deviation_log
BEGIN
    agrifin_exceptions_pkg.raise_error(
        -20009,
        'Harvest price deviation records are immutable.'
    );
END;
/

CREATE OR REPLACE TRIGGER trg_validate_loan_cap
BEFORE INSERT OR UPDATE OF amount, farmer_id
ON loans
FOR EACH ROW
BEGIN
    agrifin_utils_pkg.validate_loan_request(
        :NEW.farmer_id,
        :NEW.amount
    );
END;
/

CREATE OR REPLACE TRIGGER trg_validate_loan_rate
BEFORE INSERT OR UPDATE OF interest_rate
ON loans
FOR EACH ROW
BEGIN
    agrifin_utils_pkg.validate_interest_rate(:NEW.interest_rate);
END;
/

CREATE OR REPLACE TRIGGER trg_guard_harvest_verification
BEFORE UPDATE OF verification_status ON harvests
FOR EACH ROW
BEGIN
    IF :OLD.verification_status <> :NEW.verification_status
       AND (
           :OLD.verification_status <> 'PENDING'
           OR :NEW.verification_status NOT IN ('VERIFIED', 'REJECTED')
           OR NOT agrifin_auth_pkg.has_role('MARKET_OFFICER')
           OR :NEW.verified_by IS NULL
           OR :NEW.verified_at IS NULL
       )
    THEN
        agrifin_exceptions_pkg.raise_error(
            -20009,
            'Only an authenticated Market Officer may verify a pending harvest.'
        );
    END IF;
END;
/

CREATE OR REPLACE TRIGGER trg_guard_loan_workflow
BEFORE UPDATE OF status ON loans
FOR EACH ROW
BEGIN
    IF :OLD.status <> :NEW.status THEN
        IF :OLD.status = 'PENDING'
           AND :NEW.status IN ('APPROVED', 'REJECTED')
           AND agrifin_auth_pkg.has_role('MARKET_OFFICER')
           AND :NEW.reviewed_by IS NOT NULL
           AND :NEW.reviewed_at IS NOT NULL
           AND (
               (:NEW.status = 'APPROVED' AND :NEW.approved_at IS NOT NULL)
               OR (:NEW.status = 'REJECTED' AND :NEW.approved_at IS NULL)
           )
        THEN
            NULL;
        ELSIF :OLD.status = 'APPROVED'
           AND :NEW.status = 'DISBURSED'
           AND agrifin_auth_pkg.has_role('SYSTEM_ADMIN')
           AND :NEW.disbursed_at IS NOT NULL
        THEN
            NULL;
        ELSE
            agrifin_exceptions_pkg.raise_error(
                -20009,
                'The requested loan state transition is not permitted.'
            );
        END IF;
    END IF;
END;
/

CREATE OR REPLACE TRIGGER trg_audit_farmers
AFTER INSERT OR UPDATE OR DELETE ON farmers
FOR EACH ROW
DECLARE
    l_action     VARCHAR2(10);
    l_old_values CLOB;
    l_new_values CLOB;
BEGIN
    IF INSERTING THEN
        l_action := 'INSERT';
    ELSIF UPDATING THEN
        l_action := 'UPDATE';
    ELSE
        l_action := 'DELETE';
    END IF;

    IF UPDATING OR DELETING THEN
        SELECT JSON_OBJECT(
            'FARMER_ID' VALUE :OLD.farmer_id,
            'NAME' VALUE :OLD.name,
            'DISTRICT_ID' VALUE :OLD.district_id,
            'STATUS' VALUE :OLD.status,
            'REGISTERED_AT' VALUE :OLD.registered_at
            NULL ON NULL RETURNING CLOB
        )
        INTO l_old_values
        FROM dual;
    END IF;

    IF INSERTING OR UPDATING THEN
        SELECT JSON_OBJECT(
            'FARMER_ID' VALUE :NEW.farmer_id,
            'NAME' VALUE :NEW.name,
            'DISTRICT_ID' VALUE :NEW.district_id,
            'STATUS' VALUE :NEW.status,
            'REGISTERED_AT' VALUE :NEW.registered_at
            NULL ON NULL RETURNING CLOB
        )
        INTO l_new_values
        FROM dual;
    END IF;

    agrifin_audit_pkg.log_change(
        'FARMERS', l_action, l_old_values, l_new_values
    );
END;
/

CREATE OR REPLACE TRIGGER trg_audit_harvests
AFTER INSERT OR UPDATE OR DELETE ON harvests
FOR EACH ROW
DECLARE
    l_action     VARCHAR2(10);
    l_old_values CLOB;
    l_new_values CLOB;
BEGIN
    IF INSERTING THEN
        l_action := 'INSERT';
    ELSIF UPDATING THEN
        l_action := 'UPDATE';
    ELSE
        l_action := 'DELETE';
    END IF;

    IF UPDATING OR DELETING THEN
        SELECT JSON_OBJECT(
            'HARVEST_ID' VALUE :OLD.harvest_id,
            'FARMER_ID' VALUE :OLD.farmer_id,
            'COMMODITY_ID' VALUE :OLD.commodity_id,
            'SEASON_CODE' VALUE :OLD.season_code,
            'HARVEST_DATE' VALUE :OLD.harvest_date,
            'QUANTITY_KG' VALUE :OLD.quantity_kg,
            'LISTING_PRICE' VALUE :OLD.listing_price,
            'WFP_BENCHMARK_PRICE' VALUE :OLD.wfp_benchmark_price,
            'DEVIATION_FLAG' VALUE :OLD.deviation_flag,
            'VERIFICATION_STATUS' VALUE :OLD.verification_status,
            'VERIFIED_BY' VALUE :OLD.verified_by,
            'VERIFIED_AT' VALUE :OLD.verified_at,
            'REVIEW_NOTES' VALUE :OLD.review_notes
            NULL ON NULL RETURNING CLOB
        )
        INTO l_old_values
        FROM dual;
    END IF;

    IF INSERTING OR UPDATING THEN
        SELECT JSON_OBJECT(
            'HARVEST_ID' VALUE :NEW.harvest_id,
            'FARMER_ID' VALUE :NEW.farmer_id,
            'COMMODITY_ID' VALUE :NEW.commodity_id,
            'SEASON_CODE' VALUE :NEW.season_code,
            'HARVEST_DATE' VALUE :NEW.harvest_date,
            'QUANTITY_KG' VALUE :NEW.quantity_kg,
            'LISTING_PRICE' VALUE :NEW.listing_price,
            'WFP_BENCHMARK_PRICE' VALUE :NEW.wfp_benchmark_price,
            'DEVIATION_FLAG' VALUE :NEW.deviation_flag,
            'VERIFICATION_STATUS' VALUE :NEW.verification_status,
            'VERIFIED_BY' VALUE :NEW.verified_by,
            'VERIFIED_AT' VALUE :NEW.verified_at,
            'REVIEW_NOTES' VALUE :NEW.review_notes
            NULL ON NULL RETURNING CLOB
        )
        INTO l_new_values
        FROM dual;
    END IF;

    agrifin_audit_pkg.log_change(
        'HARVESTS', l_action, l_old_values, l_new_values
    );
END;
/

CREATE OR REPLACE TRIGGER trg_audit_loans
AFTER INSERT OR UPDATE OR DELETE ON loans
FOR EACH ROW
DECLARE
    l_action     VARCHAR2(10);
    l_old_values CLOB;
    l_new_values CLOB;
BEGIN
    IF INSERTING THEN
        l_action := 'INSERT';
    ELSIF UPDATING THEN
        l_action := 'UPDATE';
    ELSE
        l_action := 'DELETE';
    END IF;

    IF UPDATING OR DELETING THEN
        SELECT JSON_OBJECT(
            'LOAN_ID' VALUE :OLD.loan_id,
            'FARMER_ID' VALUE :OLD.farmer_id,
            'AMOUNT' VALUE :OLD.amount,
            'INTEREST_RATE' VALUE :OLD.interest_rate,
            'STATUS' VALUE :OLD.status,
            'APPLIED_AT' VALUE :OLD.applied_at,
            'APPROVED_AT' VALUE :OLD.approved_at,
            'REVIEWED_BY' VALUE :OLD.reviewed_by,
            'REVIEWED_AT' VALUE :OLD.reviewed_at,
            'REVIEW_NOTES' VALUE :OLD.review_notes,
            'DISBURSED_AT' VALUE :OLD.disbursed_at,
            'LOAN_PURPOSE' VALUE :OLD.loan_purpose,
            'TARGET_COMMODITY_ID' VALUE :OLD.target_commodity_id,
            'REPAYMENT_TERM_MONTHS' VALUE :OLD.repayment_term_months
            NULL ON NULL RETURNING CLOB
        )
        INTO l_old_values
        FROM dual;
    END IF;

    IF INSERTING OR UPDATING THEN
        SELECT JSON_OBJECT(
            'LOAN_ID' VALUE :NEW.loan_id,
            'FARMER_ID' VALUE :NEW.farmer_id,
            'AMOUNT' VALUE :NEW.amount,
            'INTEREST_RATE' VALUE :NEW.interest_rate,
            'STATUS' VALUE :NEW.status,
            'APPLIED_AT' VALUE :NEW.applied_at,
            'APPROVED_AT' VALUE :NEW.approved_at,
            'REVIEWED_BY' VALUE :NEW.reviewed_by,
            'REVIEWED_AT' VALUE :NEW.reviewed_at,
            'REVIEW_NOTES' VALUE :NEW.review_notes,
            'DISBURSED_AT' VALUE :NEW.disbursed_at,
            'LOAN_PURPOSE' VALUE :NEW.loan_purpose,
            'TARGET_COMMODITY_ID' VALUE :NEW.target_commodity_id,
            'REPAYMENT_TERM_MONTHS' VALUE :NEW.repayment_term_months
            NULL ON NULL RETURNING CLOB
        )
        INTO l_new_values
        FROM dual;
    END IF;

    agrifin_audit_pkg.log_change(
        'LOANS', l_action, l_old_values, l_new_values
    );
END;
/

CREATE OR REPLACE TRIGGER trg_audit_repayments
AFTER INSERT OR UPDATE OR DELETE ON repayments
FOR EACH ROW
DECLARE
    l_action     VARCHAR2(10);
    l_old_values CLOB;
    l_new_values CLOB;
BEGIN
    IF INSERTING THEN
        l_action := 'INSERT';
    ELSIF UPDATING THEN
        l_action := 'UPDATE';
    ELSE
        l_action := 'DELETE';
    END IF;

    IF UPDATING OR DELETING THEN
        SELECT JSON_OBJECT(
            'REPAYMENT_ID' VALUE :OLD.repayment_id,
            'LOAN_ID' VALUE :OLD.loan_id,
            'AMOUNT_PAID' VALUE :OLD.amount_paid,
            'PAYMENT_DATE' VALUE :OLD.payment_date,
            'PAID_AT' VALUE :OLD.paid_at
            NULL ON NULL RETURNING CLOB
        )
        INTO l_old_values
        FROM dual;
    END IF;

    IF INSERTING OR UPDATING THEN
        SELECT JSON_OBJECT(
            'REPAYMENT_ID' VALUE :NEW.repayment_id,
            'LOAN_ID' VALUE :NEW.loan_id,
            'AMOUNT_PAID' VALUE :NEW.amount_paid,
            'PAYMENT_DATE' VALUE :NEW.payment_date,
            'PAID_AT' VALUE :NEW.paid_at
            NULL ON NULL RETURNING CLOB
        )
        INTO l_new_values
        FROM dual;
    END IF;

    agrifin_audit_pkg.log_change(
        'REPAYMENTS', l_action, l_old_values, l_new_values
    );
END;
/

CREATE OR REPLACE TRIGGER trg_audit_app_users
AFTER INSERT OR UPDATE OR DELETE ON app_users
FOR EACH ROW
DECLARE
    l_action                VARCHAR2(10);
    l_password_hash_changed VARCHAR2(12) := 'NOT_CHANGED';
    l_old_values            CLOB;
    l_new_values            CLOB;
BEGIN
    IF INSERTING THEN
        l_action := 'INSERT';
        l_password_hash_changed := 'SET';
    ELSIF UPDATING THEN
        l_action := 'UPDATE';
        IF :OLD.password_hash <> :NEW.password_hash THEN
            l_password_hash_changed := 'CHANGED';
        END IF;
    ELSE
        l_action := 'DELETE';
    END IF;

    IF UPDATING OR DELETING THEN
        SELECT JSON_OBJECT(
            'APP_USER_ID' VALUE :OLD.app_user_id,
            'USERNAME' VALUE :OLD.username,
            'FARMER_ID' VALUE :OLD.farmer_id,
            'STATUS' VALUE :OLD.status,
            'CREATED_AT' VALUE :OLD.created_at
            NULL ON NULL RETURNING CLOB
        )
        INTO l_old_values
        FROM dual;
    END IF;

    IF INSERTING OR UPDATING THEN
        SELECT JSON_OBJECT(
            'APP_USER_ID' VALUE :NEW.app_user_id,
            'USERNAME' VALUE :NEW.username,
            'FARMER_ID' VALUE :NEW.farmer_id,
            'STATUS' VALUE :NEW.status,
            'CREATED_AT' VALUE :NEW.created_at,
            'PASSWORD_HASH_CHANGED' VALUE l_password_hash_changed
            NULL ON NULL RETURNING CLOB
        )
        INTO l_new_values
        FROM dual;
    END IF;

    agrifin_audit_pkg.log_change(
        'APP_USERS', l_action, l_old_values, l_new_values
    );
END;
/

CREATE OR REPLACE TRIGGER trg_audit_app_roles
AFTER INSERT OR UPDATE OR DELETE ON app_roles
FOR EACH ROW
DECLARE
    l_action     VARCHAR2(10);
    l_old_values CLOB;
    l_new_values CLOB;
BEGIN
    IF INSERTING THEN
        l_action := 'INSERT';
    ELSIF UPDATING THEN
        l_action := 'UPDATE';
    ELSE
        l_action := 'DELETE';
    END IF;

    IF UPDATING OR DELETING THEN
        SELECT JSON_OBJECT(
            'ROLE_ID' VALUE :OLD.role_id,
            'ROLE_NAME' VALUE :OLD.role_name
            NULL ON NULL RETURNING CLOB
        )
        INTO l_old_values
        FROM dual;
    END IF;

    IF INSERTING OR UPDATING THEN
        SELECT JSON_OBJECT(
            'ROLE_ID' VALUE :NEW.role_id,
            'ROLE_NAME' VALUE :NEW.role_name
            NULL ON NULL RETURNING CLOB
        )
        INTO l_new_values
        FROM dual;
    END IF;

    agrifin_audit_pkg.log_change(
        'APP_ROLES', l_action, l_old_values, l_new_values
    );
END;
/

CREATE OR REPLACE TRIGGER trg_audit_app_user_roles
AFTER INSERT OR UPDATE OR DELETE ON app_user_roles
FOR EACH ROW
DECLARE
    l_action     VARCHAR2(10);
    l_old_values CLOB;
    l_new_values CLOB;
BEGIN
    IF INSERTING THEN
        l_action := 'INSERT';
    ELSIF UPDATING THEN
        l_action := 'UPDATE';
    ELSE
        l_action := 'DELETE';
    END IF;

    IF UPDATING OR DELETING THEN
        SELECT JSON_OBJECT(
            'APP_USER_ID' VALUE :OLD.app_user_id,
            'ROLE_ID' VALUE :OLD.role_id,
            'IS_ACTIVE' VALUE :OLD.is_active,
            'ASSIGNED_AT' VALUE :OLD.assigned_at
            NULL ON NULL RETURNING CLOB
        )
        INTO l_old_values
        FROM dual;
    END IF;

    IF INSERTING OR UPDATING THEN
        SELECT JSON_OBJECT(
            'APP_USER_ID' VALUE :NEW.app_user_id,
            'ROLE_ID' VALUE :NEW.role_id,
            'IS_ACTIVE' VALUE :NEW.is_active,
            'ASSIGNED_AT' VALUE :NEW.assigned_at
            NULL ON NULL RETURNING CLOB
        )
        INTO l_new_values
        FROM dual;
    END IF;

    agrifin_audit_pkg.log_change(
        'APP_USER_ROLES', l_action, l_old_values, l_new_values
    );
END;
/

CREATE OR REPLACE TRIGGER trg_audit_app_sessions
AFTER INSERT OR UPDATE OR DELETE ON app_sessions
FOR EACH ROW
DECLARE
    l_action     VARCHAR2(10);
    l_old_values CLOB;
    l_new_values CLOB;
BEGIN
    IF INSERTING THEN
        l_action := 'INSERT';
    ELSIF UPDATING THEN
        l_action := 'UPDATE';
    ELSE
        l_action := 'DELETE';
    END IF;

    IF UPDATING OR DELETING THEN
        SELECT JSON_OBJECT(
            'APP_USER_ID' VALUE :OLD.app_user_id,
            'CREATED_AT' VALUE :OLD.created_at,
            'EXPIRES_AT' VALUE :OLD.expires_at,
            'REVOKED_AT' VALUE :OLD.revoked_at
            NULL ON NULL RETURNING CLOB
        )
        INTO l_old_values
        FROM dual;
    END IF;

    IF INSERTING OR UPDATING THEN
        SELECT JSON_OBJECT(
            'APP_USER_ID' VALUE :NEW.app_user_id,
            'CREATED_AT' VALUE :NEW.created_at,
            'EXPIRES_AT' VALUE :NEW.expires_at,
            'REVOKED_AT' VALUE :NEW.revoked_at
            NULL ON NULL RETURNING CLOB
        )
        INTO l_new_values
        FROM dual;
    END IF;

    agrifin_audit_pkg.log_change(
        'APP_SESSIONS', l_action, l_old_values, l_new_values
    );
END;
/

CREATE OR REPLACE TRIGGER trg_protect_transaction_audit
BEFORE UPDATE OR DELETE ON transaction_audit
FOR EACH ROW
BEGIN
    agrifin_exceptions_pkg.raise_error(
        -20009,
        'TRANSACTION_AUDIT rows are immutable.'
    );
END;
/

CREATE OR REPLACE TRIGGER trg_guard_harvest_seasons
BEFORE INSERT OR UPDATE OR DELETE ON harvest_seasons
FOR EACH ROW
BEGIN
    agrifin_auth_pkg.require_role('SYSTEM_ADMIN');
END;
/

CREATE OR REPLACE TRIGGER trg_guard_commodity_price_policy
BEFORE INSERT OR UPDATE OR DELETE ON commodity_price_policies
FOR EACH ROW
BEGIN
    agrifin_auth_pkg.require_role('SYSTEM_ADMIN');
END;
/

CREATE OR REPLACE TRIGGER trg_audit_harvest_sales
AFTER INSERT OR UPDATE OR DELETE ON harvest_sales
FOR EACH ROW
DECLARE
    l_action VARCHAR2(10);
    l_old_values CLOB;
    l_new_values CLOB;
BEGIN
    IF INSERTING THEN
        l_action := 'INSERT';
    ELSIF UPDATING THEN
        l_action := 'UPDATE';
    ELSE
        l_action := 'DELETE';
    END IF;

    IF UPDATING OR DELETING THEN
        SELECT JSON_OBJECT(
            'SALE_ID' VALUE :OLD.sale_id,
            'HARVEST_ID' VALUE :OLD.harvest_id,
            'QUANTITY_KG' VALUE :OLD.quantity_kg,
            'PRICE_PER_KG' VALUE :OLD.price_per_kg,
            'GROSS_AMOUNT_RWF' VALUE :OLD.gross_amount_rwf,
            'SOLD_AT' VALUE :OLD.sold_at
            NULL ON NULL RETURNING CLOB
        )
        INTO l_old_values
        FROM dual;
    END IF;

    IF INSERTING OR UPDATING THEN
        SELECT JSON_OBJECT(
            'SALE_ID' VALUE :NEW.sale_id,
            'HARVEST_ID' VALUE :NEW.harvest_id,
            'QUANTITY_KG' VALUE :NEW.quantity_kg,
            'PRICE_PER_KG' VALUE :NEW.price_per_kg,
            'GROSS_AMOUNT_RWF' VALUE :NEW.gross_amount_rwf,
            'SOLD_AT' VALUE :NEW.sold_at
            NULL ON NULL RETURNING CLOB
        )
        INTO l_new_values
        FROM dual;
    END IF;

    agrifin_audit_pkg.log_change(
        'HARVEST_SALES', l_action, l_old_values, l_new_values
    );
END;
/

CREATE OR REPLACE TRIGGER trg_audit_commodity_price_policies
AFTER INSERT OR UPDATE OR DELETE ON commodity_price_policies
FOR EACH ROW
DECLARE
    l_action VARCHAR2(10);
    l_old_values CLOB;
    l_new_values CLOB;
BEGIN
    IF INSERTING THEN
        l_action := 'INSERT';
    ELSIF UPDATING THEN
        l_action := 'UPDATE';
    ELSE
        l_action := 'DELETE';
    END IF;

    IF UPDATING OR DELETING THEN
        SELECT JSON_OBJECT(
            'COMMODITY_ID' VALUE :OLD.commodity_id,
            'MINIMUM_PRICE_RWF' VALUE :OLD.minimum_price_rwf,
            'AGREED_PRICE_RWF' VALUE :OLD.agreed_price_rwf,
            'MAXIMUM_PRICE_RWF' VALUE :OLD.maximum_price_rwf,
            'UPDATED_BY' VALUE :OLD.updated_by,
            'UPDATED_AT' VALUE :OLD.updated_at
            NULL ON NULL RETURNING CLOB
        )
        INTO l_old_values
        FROM dual;
    END IF;

    IF INSERTING OR UPDATING THEN
        SELECT JSON_OBJECT(
            'COMMODITY_ID' VALUE :NEW.commodity_id,
            'MINIMUM_PRICE_RWF' VALUE :NEW.minimum_price_rwf,
            'AGREED_PRICE_RWF' VALUE :NEW.agreed_price_rwf,
            'MAXIMUM_PRICE_RWF' VALUE :NEW.maximum_price_rwf,
            'UPDATED_BY' VALUE :NEW.updated_by,
            'UPDATED_AT' VALUE :NEW.updated_at
            NULL ON NULL RETURNING CLOB
        )
        INTO l_new_values
        FROM dual;
    END IF;

    agrifin_audit_pkg.log_change(
        'COMMODITY_PRICE_POLICIES', l_action, l_old_values, l_new_values
    );
END;
/

CREATE OR REPLACE TRIGGER trg_audit_credit_risk_policy
AFTER INSERT OR UPDATE OR DELETE ON credit_risk_policy
FOR EACH ROW
DECLARE
    l_action VARCHAR2(10);
    l_old_values CLOB;
    l_new_values CLOB;
BEGIN
    IF INSERTING THEN
        l_action := 'INSERT';
    ELSIF UPDATING THEN
        l_action := 'UPDATE';
    ELSE
        l_action := 'DELETE';
    END IF;

    IF UPDATING OR DELETING THEN
        SELECT JSON_OBJECT(
            'POLICY_ID' VALUE :OLD.policy_id,
            'BASE_INTEREST_RATE_PCT' VALUE :OLD.base_interest_rate_pct,
            'LATE_PAYMENT_PREMIUM_PCT' VALUE :OLD.late_payment_premium_pct,
            'DEFAULT_PREMIUM_PCT' VALUE :OLD.default_premium_pct,
            'MAXIMUM_INTEREST_RATE_PCT' VALUE :OLD.maximum_interest_rate_pct,
            'GRACE_PERIOD_DAYS' VALUE :OLD.grace_period_days
            NULL ON NULL RETURNING CLOB
        )
        INTO l_old_values
        FROM dual;
    END IF;

    IF INSERTING OR UPDATING THEN
        SELECT JSON_OBJECT(
            'POLICY_ID' VALUE :NEW.policy_id,
            'BASE_INTEREST_RATE_PCT' VALUE :NEW.base_interest_rate_pct,
            'LATE_PAYMENT_PREMIUM_PCT' VALUE :NEW.late_payment_premium_pct,
            'DEFAULT_PREMIUM_PCT' VALUE :NEW.default_premium_pct,
            'MAXIMUM_INTEREST_RATE_PCT' VALUE :NEW.maximum_interest_rate_pct,
            'GRACE_PERIOD_DAYS' VALUE :NEW.grace_period_days,
            'UPDATED_BY' VALUE :NEW.updated_by,
            'UPDATED_AT' VALUE :NEW.updated_at
            NULL ON NULL RETURNING CLOB
        )
        INTO l_new_values
        FROM dual;
    END IF;

    agrifin_audit_pkg.log_change(
        'CREDIT_RISK_POLICY', l_action, l_old_values, l_new_values
    );
END;
/

CREATE OR REPLACE TRIGGER trg_audit_credit_score_history
AFTER INSERT OR UPDATE OR DELETE ON farmer_credit_score_history
FOR EACH ROW
DECLARE
    l_action VARCHAR2(10);
    l_old_values CLOB;
    l_new_values CLOB;
BEGIN
    IF INSERTING THEN
        l_action := 'INSERT';
    ELSIF UPDATING THEN
        l_action := 'UPDATE';
    ELSE
        l_action := 'DELETE';
    END IF;

    IF UPDATING OR DELETING THEN
        SELECT JSON_OBJECT(
            'SCORE_HISTORY_ID' VALUE :OLD.score_history_id,
            'FARMER_ID' VALUE :OLD.farmer_id,
            'CREDIT_SCORE' VALUE :OLD.credit_score,
            'REASON' VALUE :OLD.reason,
            'LOAN_ID' VALUE :OLD.loan_id,
            'REPAYMENT_ID' VALUE :OLD.repayment_id,
            'RECORDED_AT' VALUE :OLD.recorded_at
            NULL ON NULL RETURNING CLOB
        )
        INTO l_old_values
        FROM dual;
    END IF;

    IF INSERTING OR UPDATING THEN
        SELECT JSON_OBJECT(
            'SCORE_HISTORY_ID' VALUE :NEW.score_history_id,
            'FARMER_ID' VALUE :NEW.farmer_id,
            'CREDIT_SCORE' VALUE :NEW.credit_score,
            'REASON' VALUE :NEW.reason,
            'LOAN_ID' VALUE :NEW.loan_id,
            'REPAYMENT_ID' VALUE :NEW.repayment_id,
            'RECORDED_AT' VALUE :NEW.recorded_at
            NULL ON NULL RETURNING CLOB
        )
        INTO l_new_values
        FROM dual;
    END IF;

    agrifin_audit_pkg.log_change(
        'FARMER_CREDIT_SCORE_HISTORY', l_action, l_old_values, l_new_values
    );
END;
/

CREATE OR REPLACE TRIGGER trg_audit_loan_schedule
AFTER INSERT OR UPDATE OR DELETE ON loan_repayment_schedules
FOR EACH ROW
DECLARE
    l_action VARCHAR2(10);
    l_old_values CLOB;
    l_new_values CLOB;
BEGIN
    IF INSERTING THEN
        l_action := 'INSERT';
    ELSIF UPDATING THEN
        l_action := 'UPDATE';
    ELSE
        l_action := 'DELETE';
    END IF;

    IF UPDATING OR DELETING THEN
        SELECT JSON_OBJECT(
            'SCHEDULE_ID' VALUE :OLD.schedule_id,
            'LOAN_ID' VALUE :OLD.loan_id,
            'INSTALLMENT_NUMBER' VALUE :OLD.installment_number,
            'DUE_DATE' VALUE :OLD.due_date,
            'EXPECTED_AMOUNT' VALUE :OLD.expected_amount
            NULL ON NULL RETURNING CLOB
        )
        INTO l_old_values
        FROM dual;
    END IF;

    IF INSERTING OR UPDATING THEN
        SELECT JSON_OBJECT(
            'SCHEDULE_ID' VALUE :NEW.schedule_id,
            'LOAN_ID' VALUE :NEW.loan_id,
            'INSTALLMENT_NUMBER' VALUE :NEW.installment_number,
            'DUE_DATE' VALUE :NEW.due_date,
            'EXPECTED_AMOUNT' VALUE :NEW.expected_amount
            NULL ON NULL RETURNING CLOB
        )
        INTO l_new_values
        FROM dual;
    END IF;

    agrifin_audit_pkg.log_change(
        'LOAN_REPAYMENT_SCHEDULES', l_action, l_old_values, l_new_values
    );
END;
/

CREATE OR REPLACE TRIGGER trg_audit_repayment_allocations
AFTER INSERT OR UPDATE OR DELETE ON loan_repayment_allocations
FOR EACH ROW
DECLARE
    l_action VARCHAR2(10);
    l_old_values CLOB;
    l_new_values CLOB;
BEGIN
    IF INSERTING THEN
        l_action := 'INSERT';
    ELSIF UPDATING THEN
        l_action := 'UPDATE';
    ELSE
        l_action := 'DELETE';
    END IF;

    IF UPDATING OR DELETING THEN
        SELECT JSON_OBJECT(
            'ALLOCATION_ID' VALUE :OLD.allocation_id,
            'REPAYMENT_ID' VALUE :OLD.repayment_id,
            'SCHEDULE_ID' VALUE :OLD.schedule_id,
            'AMOUNT_ALLOCATED' VALUE :OLD.amount_allocated
            NULL ON NULL RETURNING CLOB
        )
        INTO l_old_values
        FROM dual;
    END IF;

    IF INSERTING OR UPDATING THEN
        SELECT JSON_OBJECT(
            'ALLOCATION_ID' VALUE :NEW.allocation_id,
            'REPAYMENT_ID' VALUE :NEW.repayment_id,
            'SCHEDULE_ID' VALUE :NEW.schedule_id,
            'AMOUNT_ALLOCATED' VALUE :NEW.amount_allocated
            NULL ON NULL RETURNING CLOB
        )
        INTO l_new_values
        FROM dual;
    END IF;

    agrifin_audit_pkg.log_change(
        'LOAN_REPAYMENT_ALLOCATIONS', l_action, l_old_values, l_new_values
    );
END;
/
