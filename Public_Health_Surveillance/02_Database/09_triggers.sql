
-- PHDS TRIGGERS AND BUSINESS RULES

SET SERVEROUTPUT ON;

-- 1. Extend weekly reports table

ALTER TABLE weekly_reports ADD (
    recovered_cases NUMBER DEFAULT 0 NOT NULL,
    late_submission VARCHAR2(3) DEFAULT 'NO' NOT NULL
);

ALTER TABLE weekly_reports
ADD CONSTRAINT chk_late_submission
CHECK (late_submission IN ('YES', 'NO'));

ALTER TABLE weekly_reports
ADD CONSTRAINT chk_report_outcomes
CHECK (
    recovered_cases >= 0
    AND deaths >= 0
    AND recovered_cases = TRUNC(recovered_cases)
    AND deaths = TRUNC(deaths)
    AND recovered_cases + deaths <= confirmed_cases
);

COMMIT;

-- 2. Validate weekly surveillance reports

CREATE OR REPLACE TRIGGER trg_validate_weekly_report
BEFORE INSERT OR UPDATE ON weekly_reports
FOR EACH ROW
DECLARE
    v_facility_status health_facilities.status%TYPE;
    v_user_status app_users.status%TYPE;
    v_user_facility app_users.facility_id%TYPE;
    v_role_name user_roles.role_name%TYPE;
BEGIN
    -- Business Rule 1: Logical case count bounds

    IF :NEW.suspected_cases < 0
       OR :NEW.confirmed_cases < 0
       OR :NEW.recovered_cases < 0
       OR :NEW.deaths < 0
       OR :NEW.suspected_cases <> TRUNC(:NEW.suspected_cases)
       OR :NEW.confirmed_cases <> TRUNC(:NEW.confirmed_cases)
       OR :NEW.recovered_cases <> TRUNC(:NEW.recovered_cases)
       OR :NEW.deaths <> TRUNC(:NEW.deaths) THEN

        RAISE_APPLICATION_ERROR(
            -20020,
            'Case counts must be non-negative integers.'
        );
    END IF;

    IF :NEW.recovered_cases + :NEW.deaths >
       :NEW.confirmed_cases THEN

        RAISE_APPLICATION_ERROR(
            -20021,
            'Recoveries and deaths cannot exceed confirmed cases.'
        );
    END IF;

    -- Business Rule 2: Active facility verification

    IF INSERTING THEN

        SELECT status
        INTO v_facility_status
        FROM health_facilities
        WHERE facility_id = :NEW.facility_id;

        IF v_facility_status <> 'ACTIVE' THEN
            RAISE_APPLICATION_ERROR(
                -20022,
                'Inactive facilities cannot submit reports.'
            );
        END IF;

        -- Business Rule 3: Reporting account validation

        SELECT u.status, u.facility_id, r.role_name
        INTO v_user_status, v_user_facility, v_role_name
        FROM app_users u
        JOIN user_roles r ON u.role_id = r.role_id
        WHERE u.user_id = :NEW.submitted_by;

        IF v_user_status <> 'ACTIVE' THEN
            RAISE_APPLICATION_ERROR(
                -20023,
                'Inactive users cannot submit reports.'
            );
        END IF;

        IF v_role_name <> 'DATA_CLERK' THEN
            RAISE_APPLICATION_ERROR(
                -20024,
                'Only data clerks can submit weekly reports.'
            );
        END IF;

        IF v_user_facility IS NULL
           OR v_user_facility <> :NEW.facility_id THEN

            RAISE_APPLICATION_ERROR(
                -20025,
                'Users can only submit reports for their assigned facility.'
            );
        END IF;

    END IF;

EXCEPTION
    WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(
            -20026,
            'Invalid health facility or reporting user.'
        );
END;
/

SHOW ERRORS TRIGGER trg_validate_weekly_report;

-- 3. Automatically flag late weekly reports
-- Business Rule 5: Late Reporting Flag

CREATE OR REPLACE TRIGGER trg_late_submission
BEFORE INSERT OR UPDATE OF week_start, submitted_at, late_submission
ON weekly_reports
FOR EACH ROW
BEGIN
    :NEW.week_start := TRUNC(:NEW.week_start, 'IW');

    IF :NEW.submitted_at IS NULL THEN
        :NEW.submitted_at := SYSTIMESTAMP;
    END IF;

    IF CAST(:NEW.submitted_at AS DATE) >=
       :NEW.week_start + 14 THEN

        :NEW.late_submission := 'YES';

    ELSE
        :NEW.late_submission := 'NO';

    END IF;
END;
/

SHOW ERRORS TRIGGER trg_late_submission;

-- 4. Three-year historical outbreak baseline

CREATE OR REPLACE VIEW vw_outbreak_baseline AS

WITH weekly_data AS (
    SELECT
        record_id,
        country_id,
        disease_id,
        report_date,
        period_start_date,
        cases,
        TO_NUMBER(
            TO_CHAR(period_start_date, 'IYYY')
        ) AS epi_year,
        TO_NUMBER(
            TO_CHAR(period_start_date, 'IW')
        ) AS epi_week
    FROM surveillance_records
    WHERE batch_id = 2
      AND period_type = 'WEEKLY'
      AND case_type = 'SUSPECTED'
      AND cases IS NOT NULL
      AND period_start_date IS NOT NULL
),
historical_baseline AS (
    SELECT
        c.record_id,
        c.country_id,
        c.disease_id,
        c.report_date,
        c.epi_year,
        c.epi_week,
        c.cases AS current_cases,
        COUNT(DISTINCT h.epi_year) AS historical_years,
        AVG(h.cases) AS historical_average
    FROM weekly_data c
    JOIN weekly_data h
      ON h.country_id = c.country_id
     AND h.disease_id = c.disease_id
     AND h.epi_week = c.epi_week
     AND h.epi_year BETWEEN c.epi_year - 3
                        AND c.epi_year - 1
    GROUP BY
        c.record_id,
        c.country_id,
        c.disease_id,
        c.report_date,
        c.epi_year,
        c.epi_week,
        c.cases
    HAVING COUNT(DISTINCT h.epi_year) = 3
)
SELECT
    record_id,
    country_id,
    disease_id,
    report_date,
    epi_year,
    epi_week,
    current_cases,
    historical_years,
    ROUND(historical_average, 2) AS historical_average,
    ROUND(historical_average * 1.5, 2) AS threshold_cases,

    CASE
        WHEN historical_average > 0 THEN
            ROUND(
                (current_cases - historical_average)
                / historical_average * 100, 2
            )
        ELSE NULL
    END AS percentage_increase,

    CASE
        WHEN historical_average = 0 THEN
            'ZERO BASELINE'
        WHEN current_cases >= historical_average * 1.5 THEN
            'ALERT'
        ELSE
            'NORMAL'
    END AS outbreak_status

FROM historical_baseline;

-- 5. Generate historical baseline outbreak alerts

CREATE OR REPLACE PROCEDURE pr_baseline_alerts
IS
    v_alert_count NUMBER;
BEGIN
    INSERT INTO outbreak_alerts (
        country_id,
        disease_id,
        alert_date,
        alert_level,
        observed_cases,
        threshold_cases,
        description,
        status
    )
    SELECT
        v.country_id,
        v.disease_id,
        CAST(v.report_date AS TIMESTAMP),

        CASE
            WHEN v.percentage_increase >= 200
                THEN 'CRITICAL'
            WHEN v.percentage_increase >= 100
                THEN 'HIGH'
            ELSE 'MEDIUM'
        END,

        v.current_cases,
        v.threshold_cases,

        'Historical IDSR baseline alert - Record: '
        || v.record_id
        || ' - Increase: '
        || v.percentage_increase
        || '%',

        'OPEN'

    FROM vw_outbreak_baseline v
    WHERE v.outbreak_status = 'ALERT'

    AND NOT EXISTS (
        SELECT 1
        FROM outbreak_alerts a
        WHERE a.country_id = v.country_id
          AND a.disease_id = v.disease_id
          AND a.description LIKE
              'Historical IDSR baseline alert - Record: '
              || v.record_id
              || ' - Increase:%'
    );

    v_alert_count := SQL%ROWCOUNT;

    DBMS_OUTPUT.PUT_LINE(
        'Baseline alerts generated: ' || v_alert_count
    );
END;
/

SHOW ERRORS PROCEDURE pr_baseline_alerts;

-- 6. Automatic facility outbreak detection
-- Business Rule 4

CREATE OR REPLACE TRIGGER trg_facility_outbreak
FOR INSERT ON weekly_reports
COMPOUND TRIGGER

    TYPE t_report_ids IS TABLE OF NUMBER
        INDEX BY PLS_INTEGER;

    v_reports t_report_ids;

    AFTER EACH ROW IS
    BEGIN
        v_reports(v_reports.COUNT + 1) := :NEW.report_id;
    END AFTER EACH ROW;

    AFTER STATEMENT IS

        v_report weekly_reports%ROWTYPE;
        v_average NUMBER;
        v_years NUMBER;
        v_country_id NUMBER;
        v_increase NUMBER;
        v_level VARCHAR2(15);

    BEGIN

        FOR i IN 1 .. v_reports.COUNT LOOP

            SELECT *
            INTO v_report
            FROM weekly_reports
            WHERE report_id = v_reports(i);

            SELECT
                AVG(confirmed_cases),
                COUNT(DISTINCT TO_CHAR(week_start, 'IYYY'))
            INTO v_average, v_years
            FROM weekly_reports
            WHERE facility_id = v_report.facility_id
              AND disease_id = v_report.disease_id
              AND status = 'VERIFIED'
              AND TO_CHAR(week_start, 'IW') =
                  TO_CHAR(v_report.week_start, 'IW')
              AND TO_NUMBER(TO_CHAR(week_start, 'IYYY'))
                  BETWEEN
                  TO_NUMBER(TO_CHAR(
                      v_report.week_start, 'IYYY'
                  )) - 3
                  AND
                  TO_NUMBER(TO_CHAR(
                      v_report.week_start, 'IYYY'
                  )) - 1;

            IF v_years = 3
               AND v_average > 0
               AND v_report.confirmed_cases >=
                   v_average * 1.5 THEN

                v_increase :=
                    (v_report.confirmed_cases - v_average)
                    / v_average * 100;

                IF v_increase >= 200 THEN
                    v_level := 'CRITICAL';
                ELSIF v_increase >= 100 THEN
                    v_level := 'HIGH';
                ELSE
                    v_level := 'MEDIUM';
                END IF;

                SELECT country_id
                INTO v_country_id
                FROM health_facilities
                WHERE facility_id = v_report.facility_id;

                INSERT INTO outbreak_alerts (
                    country_id,
                    disease_id,
                    facility_id,
                    report_id,
                    alert_date,
                    alert_level,
                    observed_cases,
                    threshold_cases,
                    description,
                    status
                )
                VALUES (
                    v_country_id,
                    v_report.disease_id,
                    v_report.facility_id,
                    v_report.report_id,
                    SYSTIMESTAMP,
                    v_level,
                    v_report.confirmed_cases,
                    v_average * 1.5,
                    'Facility outbreak investigation alert. '
                    || 'Historical average: '
                    || ROUND(v_average, 2)
                    || '. Increase: '
                    || ROUND(v_increase, 2)
                    || '%',
                    'OPEN'
                );

            END IF;

        END LOOP;

    END AFTER STATEMENT;

END trg_facility_outbreak;
/

SHOW ERRORS TRIGGER trg_facility_outbreak;

-- 7. Extend account access control

ALTER TABLE app_users
DROP CONSTRAINT chk_user_status;

ALTER TABLE app_users
ADD CONSTRAINT chk_user_status
CHECK (status IN ('ACTIVE', 'INACTIVE', 'LOCKED'));

COMMIT;

-- 8. Application user session management

CREATE OR REPLACE PACKAGE pkg_user_session AS

    PROCEDURE set_user(p_user_id IN NUMBER);

    FUNCTION get_user_id RETURN NUMBER;

    PROCEDURE clear_user;

END pkg_user_session;
/

CREATE OR REPLACE PACKAGE BODY pkg_user_session AS

    g_user_id NUMBER;

    PROCEDURE set_user(p_user_id IN NUMBER)
    IS
        v_status app_users.status%TYPE;
    BEGIN

        g_user_id := NULL;

        SELECT status
        INTO v_status
        FROM app_users
        WHERE user_id = p_user_id;

        IF v_status <> 'ACTIVE' THEN
            RAISE_APPLICATION_ERROR(
                -20030,
                'Inactive or locked account. Access denied.'
            );
        END IF;

        g_user_id := p_user_id;

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(
                -20031,
                'Invalid application user.'
            );
    END set_user;


    FUNCTION get_user_id RETURN NUMBER
    IS
    BEGIN
        RETURN g_user_id;
    END get_user_id;


    PROCEDURE clear_user
    IS
    BEGIN
        g_user_id := NULL;
    END clear_user;

END pkg_user_session;
/

SHOW ERRORS PACKAGE pkg_user_session;
SHOW ERRORS PACKAGE BODY pkg_user_session;

-- 9. Enforce authenticated report access

CREATE OR REPLACE TRIGGER trg_report_access
BEFORE INSERT OR UPDATE ON weekly_reports
FOR EACH ROW

DECLARE
    v_user_id NUMBER;
    v_status app_users.status%TYPE;
    v_facility_id app_users.facility_id%TYPE;
    v_role user_roles.role_name%TYPE;

BEGIN

    v_user_id := pkg_user_session.get_user_id();

    IF v_user_id IS NULL THEN
        RAISE_APPLICATION_ERROR(
            -20032, 'Authentication required.'
        );
    END IF;

    SELECT u.status, u.facility_id, r.role_name
    INTO v_status, v_facility_id, v_role
    FROM app_users u
    JOIN user_roles r ON u.role_id = r.role_id
    WHERE u.user_id = v_user_id;

    IF v_status <> 'ACTIVE' THEN
        RAISE_APPLICATION_ERROR(
            -20033, 'Inactive or locked account.'
        );
    END IF;

    IF INSERTING THEN

        IF v_role <> 'DATA_CLERK'
           OR v_facility_id IS NULL
           OR v_facility_id <> :NEW.facility_id
           OR v_user_id <> :NEW.submitted_by THEN

            RAISE_APPLICATION_ERROR(
                -20034, 'Unauthorized report submission.'
            );

        END IF;

        IF :NEW.status <> 'PENDING' THEN
            RAISE_APPLICATION_ERROR(
                -20035, 'New reports must be pending.'
            );
        END IF;

        :NEW.submitted_at := SYSTIMESTAMP;

    ELSIF UPDATING THEN

        IF v_role = 'DATA_CLERK' THEN

            IF v_facility_id IS NULL
               OR v_facility_id <> :OLD.facility_id
               OR :OLD.status <> 'PENDING'
               OR :NEW.status <> 'PENDING' THEN

                RAISE_APPLICATION_ERROR(
                    -20036, 'Unauthorized report modification.'
                );

            END IF;

        ELSIF v_role <> 'EPIDEMIOLOGIST' THEN

            RAISE_APPLICATION_ERROR(
                -20037, 'Role cannot modify reports.'
            );

        END IF;

        IF :NEW.facility_id <> :OLD.facility_id
           OR :NEW.submitted_by <> :OLD.submitted_by
           OR :NEW.disease_id <> :OLD.disease_id
           OR :NEW.week_start <> :OLD.week_start
           OR :NEW.report_id <> :OLD.report_id THEN

            RAISE_APPLICATION_ERROR(
                -20038, 'Report identity cannot be changed.'
            );

        END IF;

        :NEW.submitted_at := :OLD.submitted_at;

    END IF;

    -- Calculate late submission using protected timestamp

    IF CAST(:NEW.submitted_at AS DATE) >=
       TRUNC(:NEW.week_start, 'IW') + 14 THEN
        :NEW.late_submission := 'YES';
    ELSE
        :NEW.late_submission := 'NO';
    END IF;

EXCEPTION
    WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(
            -20039, 'Invalid application user.'
        );

END;
/

SHOW ERRORS TRIGGER trg_report_access;

-- 10. Consolidate late submission logic

ALTER TRIGGER trg_late_submission DISABLE;

-- ==========================================
-- 11. ADMINISTRATIVE ACCESS CONTROL
-- ==========================================

CREATE OR REPLACE TRIGGER trg_facility_admin_access
BEFORE INSERT OR UPDATE OR DELETE
ON health_facilities
FOR EACH ROW
BEGIN

    pkg_security.require_role('ADMIN');

    IF DELETING THEN
        RAISE_APPLICATION_ERROR(
            -20104,
            'Facilities cannot be deleted. Set status to INACTIVE.'
        );
    END IF;

END;
/

SHOW ERRORS TRIGGER trg_facility_admin_access;

-- Protect application user accounts

CREATE OR REPLACE TRIGGER trg_user_admin_access
FOR INSERT OR UPDATE OR DELETE ON app_users
COMPOUND TRIGGER

    v_user_id NUMBER;

    BEFORE STATEMENT IS
    BEGIN
        pkg_security.require_role('ADMIN');
        v_user_id := pkg_user_session.get_user_id();
    END BEFORE STATEMENT;

    BEFORE EACH ROW IS
    BEGIN
        IF DELETING THEN
            RAISE_APPLICATION_ERROR(
                -20105,
                'User accounts cannot be deleted.'
            );
        END IF;

        IF UPDATING THEN
            IF :OLD.user_id = v_user_id
               AND (:NEW.status <> :OLD.status
                    OR :NEW.role_id <> :OLD.role_id) THEN
                RAISE_APPLICATION_ERROR(
                    -20106,
                    'Administrators cannot change their own status or role.'
                );
            END IF;
        END IF;
    END BEFORE EACH ROW;

END trg_user_admin_access;
/

SHOW ERRORS TRIGGER trg_user_admin_access;

-- Prevent deletion of weekly surveillance reports

CREATE OR REPLACE TRIGGER trg_prevent_report_delete
BEFORE DELETE ON weekly_reports
FOR EACH ROW
BEGIN

    pkg_security.require_active_user();

    RAISE_APPLICATION_ERROR(
        -20107,
        'Weekly surveillance reports cannot be deleted.'
    );

END;
/

SHOW ERRORS TRIGGER trg_prevent_report_delete;

-- Prevent modifications for inactive facilities

CREATE OR REPLACE TRIGGER trg_active_facility_update
BEFORE UPDATE ON weekly_reports
FOR EACH ROW
DECLARE

    v_status health_facilities.status%TYPE;

BEGIN

    SELECT status
    INTO v_status
    FROM health_facilities
    WHERE facility_id = :NEW.facility_id;

    IF v_status <> 'ACTIVE' THEN

        RAISE_APPLICATION_ERROR(
            -20108,
            'Reports belonging to inactive facilities cannot be modified.'
        );

    END IF;

END;
/

SHOW ERRORS TRIGGER trg_active_facility_update;

-- END OF TRIGGERS AND BUSINESS RULES
