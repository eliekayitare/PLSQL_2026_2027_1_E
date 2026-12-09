CREATE OR REPLACE PACKAGE agrifin_exceptions_pkg AS
    e_farmer_inactive      EXCEPTION;
    PRAGMA EXCEPTION_INIT(e_farmer_inactive, -20001);

    e_farmer_not_found     EXCEPTION;
    PRAGMA EXCEPTION_INIT(e_farmer_not_found, -20002);

    e_price_deviation      EXCEPTION;
    PRAGMA EXCEPTION_INIT(e_price_deviation, -20003);

    e_missing_benchmark    EXCEPTION;
    PRAGMA EXCEPTION_INIT(e_missing_benchmark, -20004);

    e_loan_exceeds_cap     EXCEPTION;
    PRAGMA EXCEPTION_INIT(e_loan_exceeds_cap, -20005);

    e_insufficient_history EXCEPTION;
    PRAGMA EXCEPTION_INIT(e_insufficient_history, -20006);

    e_rate_exceeds_max     EXCEPTION;
    PRAGMA EXCEPTION_INIT(e_rate_exceeds_max, -20007);

    e_invalid_risk_tier    EXCEPTION;
    PRAGMA EXCEPTION_INIT(e_invalid_risk_tier, -20008);

    e_unauthorized_access  EXCEPTION;
    PRAGMA EXCEPTION_INIT(e_unauthorized_access, -20009);

    e_audit_failure        EXCEPTION;
    PRAGMA EXCEPTION_INIT(e_audit_failure, -20010);

    PROCEDURE raise_error(
        p_code    IN NUMBER,
        p_message IN VARCHAR2 DEFAULT NULL
    );
END agrifin_exceptions_pkg;
/

CREATE OR REPLACE PACKAGE BODY agrifin_exceptions_pkg AS
    PROCEDURE raise_error(
        p_code    IN NUMBER,
        p_message IN VARCHAR2
    ) IS
        l_message VARCHAR2(500);
    BEGIN
        IF p_code IS NULL OR p_code NOT BETWEEN -20999 AND -20000 THEN
            RAISE_APPLICATION_ERROR(
                -20999,
                'Invalid AgriFin application error code.'
            );
        END IF;

        IF p_message IS NOT NULL THEN
            l_message := 'AGRIFIN-' || TO_CHAR(ABS(p_code)) || ': ' || p_message;
        ELSE
            CASE p_code
                WHEN -20001 THEN l_message := 'Farmer account is INACTIVE.';
                WHEN -20002 THEN l_message := 'Farmer ID was not found.';
                WHEN -20003 THEN
                    l_message := 'Harvest price deviates by more than 20% from the WFP benchmark.';
                WHEN -20004 THEN
                    l_message := 'No WFP benchmark price is available for this commodity and date.';
                WHEN -20005 THEN
                    l_message := 'Loan amount exceeds the 50% cap of the last two seasons harvest value.';
                WHEN -20006 THEN
                    l_message := 'Insufficient harvest history; at least two seasons are required.';
                WHEN -20007 THEN
                    l_message := 'Interest rate exceeds the maximum allowed 15%.';
                WHEN -20008 THEN l_message := 'Invalid risk tier specified.';
                WHEN -20009 THEN l_message := 'Unauthorized access.';
                WHEN -20010 THEN l_message := 'Audit trail logging failed.';
                ELSE
                    l_message := 'AgriFin business rule violation (' ||
                        TO_CHAR(p_code) || ').';
            END CASE;
        END IF;

        RAISE_APPLICATION_ERROR(p_code, l_message);
    END raise_error;
END agrifin_exceptions_pkg;
/
