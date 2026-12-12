CREATE OR REPLACE PACKAGE pkg_ops AS
    e_circuit_not_found EXCEPTION;
    e_note_required     EXCEPTION;
    e_season_locked     EXCEPTION;
    e_invalid_report    EXCEPTION;
    PRAGMA EXCEPTION_INIT(e_circuit_not_found, -20030);
    PRAGMA EXCEPTION_INIT(e_note_required, -20031);
    PRAGMA EXCEPTION_INIT(e_season_locked, -20032);
    PRAGMA EXCEPTION_INIT(e_invalid_report, -20033);

    g_override BOOLEAN := FALSE;

    PROCEDURE approve_circuit (p_username IN VARCHAR2, p_circuit_id IN NUMBER);
    PROCEDURE suspend_circuit (p_username IN VARCHAR2, p_circuit_id IN NUMBER, p_reason IN VARCHAR2);
    PROCEDURE flag_circuit (p_username IN VARCHAR2, p_circuit_id IN NUMBER);
    PROCEDURE log_inspection (p_username IN VARCHAR2, p_circuit_id IN NUMBER,
                              p_severity IN VARCHAR2, p_description IN VARCHAR2);
    PROCEDURE report_breakdown (p_username IN VARCHAR2, p_race_id IN NUMBER, p_driver_id IN NUMBER,
                                p_category IN VARCHAR2, p_severity IN VARCHAR2, p_description IN VARCHAR2);
    PROCEDURE set_season_lock (p_username IN VARCHAR2, p_year IN NUMBER, p_lock IN VARCHAR2);
    PROCEDURE override_result_status (p_username IN VARCHAR2, p_result_id IN NUMBER,
                                      p_status_id IN NUMBER, p_note IN VARCHAR2);
    PROCEDURE set_user_status (p_username IN VARCHAR2, p_target IN VARCHAR2, p_status IN VARCHAR2);
END pkg_ops;
/

CREATE OR REPLACE PACKAGE BODY pkg_ops AS

    c_min_reason_len CONSTANT PLS_INTEGER := 5;
    c_min_note_len   CONSTANT PLS_INTEGER := 10;

    PROCEDURE require_circuit (p_circuit_id IN NUMBER) IS
        v_count NUMBER;
    BEGIN
        SELECT COUNT(*) INTO v_count FROM circuits WHERE circuit_id = p_circuit_id;
        IF v_count = 0 THEN
            RAISE_APPLICATION_ERROR(-20030, 'Circuit ' || p_circuit_id || ' does not exist.');
        END IF;
    END require_circuit;

    PROCEDURE approve_circuit (p_username IN VARCHAR2, p_circuit_id IN NUMBER) IS
    BEGIN
        pkg_security.check_access(p_username, 'APPROVE_CERT');
        require_circuit(p_circuit_id);
        UPDATE circuits SET certification_status = 'APPROVED' WHERE circuit_id = p_circuit_id;
    END approve_circuit;

    PROCEDURE suspend_circuit (p_username IN VARCHAR2, p_circuit_id IN NUMBER, p_reason IN VARCHAR2) IS
    BEGIN
        pkg_security.check_access(p_username, 'SUSPEND_CERT');
        require_circuit(p_circuit_id);
        IF p_reason IS NULL OR LENGTH(TRIM(p_reason)) < c_min_reason_len THEN
            RAISE_APPLICATION_ERROR(-20031, 'A reason of at least ' || c_min_reason_len || ' characters is required to suspend a circuit.');
        END IF;
        UPDATE circuits SET certification_status = 'SUSPENDED' WHERE circuit_id = p_circuit_id;
        log_audit('CIRCUITS', p_circuit_id, 'UPDATE', NULL, 'suspension reason recorded', TRIM(p_reason));
    END suspend_circuit;

    PROCEDURE flag_circuit (p_username IN VARCHAR2, p_circuit_id IN NUMBER) IS
    BEGIN
        pkg_security.check_access(p_username, 'FLAG_CIRCUIT');
        require_circuit(p_circuit_id);
        UPDATE circuits SET risk_status = 'HIGH_RISK' WHERE circuit_id = p_circuit_id;
    END flag_circuit;

    PROCEDURE log_inspection (p_username IN VARCHAR2, p_circuit_id IN NUMBER,
                              p_severity IN VARCHAR2, p_description IN VARCHAR2) IS
    BEGIN
        pkg_security.check_access(p_username, 'LOG_INSPECTION');
        require_circuit(p_circuit_id);
        IF UPPER(TRIM(p_severity)) NOT IN ('LOW', 'MEDIUM', 'HIGH') THEN
            RAISE_APPLICATION_ERROR(-20033, 'Severity must be LOW, MEDIUM or HIGH.');
        END IF;
        INSERT INTO incident_reports (report_type, circuit_id, severity, description, reported_by)
        VALUES ('CIRCUIT_INSPECTION', p_circuit_id, UPPER(TRIM(p_severity)), p_description,
                pkg_security.get_user_id(p_username));
    END log_inspection;

    PROCEDURE report_breakdown (p_username IN VARCHAR2, p_race_id IN NUMBER, p_driver_id IN NUMBER,
                                p_category IN VARCHAR2, p_severity IN VARCHAR2, p_description IN VARCHAR2) IS
        v_cons      NUMBER;
        v_user_cons NUMBER;
    BEGIN
        pkg_security.check_access(p_username, 'REPORT_BREAKDOWN');

        IF UPPER(TRIM(p_category)) NOT IN ('ENGINE', 'GEARBOX', 'BRAKES', 'SUSPENSION', 'OTHER') THEN
            RAISE_APPLICATION_ERROR(-20033, 'Category must be ENGINE, GEARBOX, BRAKES, SUSPENSION or OTHER.');
        END IF;
        IF UPPER(TRIM(p_severity)) NOT IN ('LOW', 'MEDIUM', 'HIGH') THEN
            RAISE_APPLICATION_ERROR(-20033, 'Severity must be LOW, MEDIUM or HIGH.');
        END IF;

        SELECT MIN(constructor_id) INTO v_cons
        FROM race_results
        WHERE race_id = p_race_id AND driver_id = p_driver_id;
        IF v_cons IS NULL THEN
            RAISE_APPLICATION_ERROR(-20033, 'Driver ' || p_driver_id || ' has no result in race ' || p_race_id || '.');
        END IF;

        SELECT constructor_id INTO v_user_cons
        FROM app_users
        WHERE LOWER(username) = LOWER(TRIM(p_username));
        IF v_user_cons IS NOT NULL AND v_user_cons <> v_cons THEN
            RAISE_APPLICATION_ERROR(-20033, 'You can only report breakdowns for your own team.');
        END IF;

        INSERT INTO incident_reports (report_type, race_id, driver_id, constructor_id,
                                      failure_category, severity, description, reported_by)
        VALUES ('BREAKDOWN', p_race_id, p_driver_id, v_cons,
                UPPER(TRIM(p_category)), UPPER(TRIM(p_severity)), p_description,
                pkg_security.get_user_id(p_username));
    END report_breakdown;

    PROCEDURE set_season_lock (p_username IN VARCHAR2, p_year IN NUMBER, p_lock IN VARCHAR2) IS
    BEGIN
        pkg_security.check_access(p_username, 'UNLOCK_SEASON');
        IF UPPER(TRIM(p_lock)) NOT IN ('Y', 'N') THEN
            RAISE_APPLICATION_ERROR(-20033, 'Lock flag must be Y or N.');
        END IF;
        UPDATE seasons SET is_locked = UPPER(TRIM(p_lock)) WHERE season_year = p_year;
        IF SQL%ROWCOUNT = 0 THEN
            RAISE_APPLICATION_ERROR(-20033, 'Season ' || p_year || ' does not exist.');
        END IF;
    END set_season_lock;

    PROCEDURE override_result_status (p_username IN VARCHAR2, p_result_id IN NUMBER,
                                      p_status_id IN NUMBER, p_note IN VARCHAR2) IS
        v_old race_results.status_id%TYPE;
    BEGIN
        pkg_security.check_access(p_username, 'UNLOCK_SEASON');
        IF p_note IS NULL OR LENGTH(TRIM(p_note)) < c_min_note_len THEN
            RAISE_APPLICATION_ERROR(-20031, 'An override note of at least ' || c_min_note_len || ' characters is mandatory.');
        END IF;

        BEGIN
            SELECT status_id INTO v_old FROM race_results WHERE result_id = p_result_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RAISE_APPLICATION_ERROR(-20033, 'Result ' || p_result_id || ' does not exist.');
        END;

        g_override := TRUE;
        UPDATE race_results SET status_id = p_status_id WHERE result_id = p_result_id;
        g_override := FALSE;

        log_audit('RACE_RESULTS', p_result_id, 'OVERRIDE',
                  'status=' || v_old, 'status=' || p_status_id, TRIM(p_note));
    EXCEPTION
        WHEN OTHERS THEN
            g_override := FALSE;
            RAISE;
    END override_result_status;

    PROCEDURE set_user_status (p_username IN VARCHAR2, p_target IN VARCHAR2, p_status IN VARCHAR2) IS
        v_target_id NUMBER;
    BEGIN
        pkg_security.check_access(p_username, 'MANAGE_USER');
        IF UPPER(TRIM(p_status)) NOT IN ('ACTIVE', 'INACTIVE') THEN
            RAISE_APPLICATION_ERROR(-20033, 'Status must be ACTIVE or INACTIVE.');
        END IF;
        v_target_id := pkg_security.get_user_id(p_target);
        UPDATE app_users SET account_status = UPPER(TRIM(p_status)) WHERE user_id = v_target_id;
    END set_user_status;

END pkg_ops;
/

CREATE OR REPLACE TRIGGER trg_locked_season_guard
BEFORE INSERT OR UPDATE OR DELETE ON race_results
FOR EACH ROW
DECLARE
    v_locked seasons.is_locked%TYPE;
BEGIN
    SELECT s.is_locked INTO v_locked
    FROM races r
    JOIN seasons s ON s.season_year = r.season_year
    WHERE r.race_id = NVL(:NEW.race_id, :OLD.race_id);

    IF v_locked = 'Y' AND NOT pkg_ops.g_override THEN
        RAISE_APPLICATION_ERROR(-20032, 'This season is locked. Only an FIA_ADMIN override with a note can change its results.');
    END IF;
END trg_locked_season_guard;
/

CREATE OR REPLACE TRIGGER trg_high_inspection_risk
AFTER INSERT ON incident_reports
FOR EACH ROW
WHEN (NEW.report_type = 'CIRCUIT_INSPECTION' AND NEW.severity = 'HIGH')
BEGIN
    UPDATE circuits
    SET risk_status = 'HIGH_RISK'
    WHERE circuit_id = :NEW.circuit_id
      AND risk_status <> 'HIGH_RISK';
END trg_high_inspection_risk;
/

SELECT object_name, object_type, status
FROM user_objects
WHERE object_name IN ('PKG_OPS', 'TRG_LOCKED_SEASON_GUARD', 'TRG_HIGH_INSPECTION_RISK')
ORDER BY object_name, object_type;
