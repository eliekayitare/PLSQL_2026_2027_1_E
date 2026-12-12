CREATE OR REPLACE PACKAGE pkg_enforcement
AUTHID DEFINER AS

    PROCEDURE report_violation(
        p_zone_id NUMBER,
        p_violation_type_id NUMBER,
        p_suspect_fisherman_id NUMBER,
        p_description VARCHAR2
    );

    PROCEDURE investigate_report(
        p_report_id NUMBER
    );

    PROCEDURE record_inspection(
        p_report_id NUMBER,
        p_boat_id NUMBER,
        p_findings VARCHAR2,
        p_result VARCHAR2
    );

    PROCEDURE decide_report(
        p_report_id NUMBER,
        p_decision VARCHAR2
    );

    PROCEDURE issue_penalty(
        p_report_id NUMBER,
        p_penalty_type VARCHAR2,
        p_amount NUMBER
    );

    PROCEDURE review_penalty(
        p_penalty_id NUMBER,
        p_decision VARCHAR2
    );

END pkg_enforcement;
/

CREATE OR REPLACE PACKAGE BODY pkg_enforcement AS

    -- Submit suspected illegal fishing report
    PROCEDURE report_violation(
        p_zone_id NUMBER,
        p_violation_type_id NUMBER,
        p_suspect_fisherman_id NUMBER,
        p_description VARCHAR2
    ) IS
        v_district NUMBER;
        v_count NUMBER;
        v_report_id NUMBER;
    BEGIN
        pkg_security.require_role('FISHERMAN');

        IF TRIM(p_description) IS NULL THEN
            RAISE_APPLICATION_ERROR(
                -20601, 'Description is required'
            );
        END IF;

        SELECT district_id
        INTO v_district
        FROM fishing_zones
        WHERE zone_id = p_zone_id;

        pkg_security.require_district(v_district);

        SELECT COUNT(*)
        INTO v_count
        FROM violation_types
        WHERE violation_type_id = p_violation_type_id;

        IF v_count = 0 THEN
            RAISE_APPLICATION_ERROR(
                -20602, 'Invalid violation type'
            );
        END IF;

        INSERT INTO illegal_fishing_reports (
            reported_by,
            zone_id,
            violation_type_id,
            suspect_fisherman_id,
            incident_time,
            reported_at,
            description,
            status
        )
        VALUES (
            pkg_security.get_current_user_id(),
            p_zone_id,
            p_violation_type_id,
            p_suspect_fisherman_id,
            LOCALTIMESTAMP,
            LOCALTIMESTAMP,
            p_description,
            'PENDING'
        )
        RETURNING report_id INTO v_report_id;

        DBMS_OUTPUT.PUT_LINE(
            'Violation reported successfully'
        );

        DBMS_OUTPUT.PUT_LINE(
            'Report ID: ' || v_report_id
        );

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(
                -20603, 'Fishing zone not found'
            );
    END report_violation;


    -- Officer starts investigation
    PROCEDURE investigate_report(
        p_report_id NUMBER
    ) IS
        v_district NUMBER;
    BEGIN
        pkg_security.require_role('OFFICER');

        SELECT z.district_id
        INTO v_district
        FROM illegal_fishing_reports r
        JOIN fishing_zones z
            ON r.zone_id = z.zone_id
        WHERE r.report_id = p_report_id;

        pkg_security.require_district(v_district);

        UPDATE illegal_fishing_reports
        SET status = 'INVESTIGATING',
            assigned_officer =
                pkg_security.get_current_user_id()
        WHERE report_id = p_report_id
          AND status = 'PENDING';

        IF SQL%ROWCOUNT = 0 THEN
            RAISE_APPLICATION_ERROR(
                -20604, 'Report cannot be investigated'
            );
        END IF;

        DBMS_OUTPUT.PUT_LINE(
            'Investigation started successfully'
        );

    END investigate_report;


    -- Record inspection findings
    PROCEDURE record_inspection(
        p_report_id NUMBER,
        p_boat_id NUMBER,
        p_findings VARCHAR2,
        p_result VARCHAR2
    ) IS
        v_zone NUMBER;
        v_district NUMBER;
        v_status VARCHAR2(25);
        v_officer NUMBER;
        v_suspect NUMBER;
        v_count NUMBER;
    BEGIN
        pkg_security.require_role('OFFICER');

        IF p_result IS NULL OR p_result NOT IN (
            'COMPLIANT',
            'NON_COMPLIANT',
            'INCONCLUSIVE'
        ) THEN
            RAISE_APPLICATION_ERROR(
                -20605, 'Invalid inspection result'
            );
        END IF;

        IF TRIM(p_findings) IS NULL THEN
            RAISE_APPLICATION_ERROR(
                -20606, 'Inspection findings required'
            );
        END IF;

        SELECT r.zone_id,
               z.district_id,
               r.status,
               r.assigned_officer,
               r.suspect_fisherman_id
        INTO v_zone,
             v_district,
             v_status,
             v_officer,
             v_suspect
        FROM illegal_fishing_reports r
        JOIN fishing_zones z
            ON r.zone_id = z.zone_id
        WHERE r.report_id = p_report_id
        FOR UPDATE OF r.status;

        pkg_security.require_district(v_district);

        IF v_status <> 'INVESTIGATING'
           OR NVL(v_officer, -1) <>
              pkg_security.get_current_user_id() THEN
            RAISE_APPLICATION_ERROR(
                -20607, 'Authorized investigation required'
            );
        END IF;

        IF p_boat_id IS NOT NULL THEN
            SELECT COUNT(*)
            INTO v_count
            FROM boats
            WHERE boat_id = p_boat_id
              AND fisherman_id = v_suspect;

            IF v_count = 0 THEN
                RAISE_APPLICATION_ERROR(
                    -20608, 'Boat does not match report suspect'
                );
            END IF;
        END IF;

        INSERT INTO inspections (
            report_id,
            officer_id,
            boat_id,
            zone_id,
            inspection_time,
            findings,
            result
        )
        VALUES (
            p_report_id,
            pkg_security.get_current_user_id(),
            p_boat_id,
            v_zone,
            LOCALTIMESTAMP,
            p_findings,
            p_result
        );

        DBMS_OUTPUT.PUT_LINE(
            'Inspection recorded successfully'
        );

    END record_inspection;


    -- Confirm or dismiss investigated report
    PROCEDURE decide_report(
        p_report_id NUMBER,
        p_decision VARCHAR2
    ) IS
        v_district NUMBER;
        v_count NUMBER;
        v_status VARCHAR2(25);
        v_officer NUMBER;
    BEGIN
        pkg_security.require_role('OFFICER');

        IF p_decision IS NULL OR p_decision NOT IN (
            'CONFIRMED', 'DISMISSED'
        ) THEN
            RAISE_APPLICATION_ERROR(
                -20609, 'Invalid report decision'
            );
        END IF;

        SELECT z.district_id,
               r.status,
               r.assigned_officer
        INTO v_district,
             v_status,
             v_officer
        FROM illegal_fishing_reports r
        JOIN fishing_zones z
            ON r.zone_id = z.zone_id
        WHERE r.report_id = p_report_id
        FOR UPDATE OF r.status;

        pkg_security.require_district(v_district);

        IF v_status <> 'INVESTIGATING'
           OR NVL(v_officer, -1) <>
              pkg_security.get_current_user_id() THEN
            RAISE_APPLICATION_ERROR(
                -20610, 'Authorized investigation required'
            );
        END IF;

        IF p_decision = 'CONFIRMED' THEN
            SELECT COUNT(*)
            INTO v_count
            FROM inspections
            WHERE report_id = p_report_id
              AND result = 'NON_COMPLIANT';

            IF v_count = 0 THEN
                RAISE_APPLICATION_ERROR(
                    -20611, 'Supporting inspection required'
                );
            END IF;
        END IF;

        UPDATE illegal_fishing_reports
        SET status = p_decision
        WHERE report_id = p_report_id;

        DBMS_OUTPUT.PUT_LINE(
            'Report decision: ' || p_decision
        );

    END decide_report;


    -- Submit demonstration penalty
    PROCEDURE issue_penalty(
        p_report_id NUMBER,
        p_penalty_type VARCHAR2,
        p_amount NUMBER
    ) IS
        v_district NUMBER;
        v_fisherman NUMBER;
        v_status VARCHAR2(25);
        v_officer NUMBER;
        v_count NUMBER;
    BEGIN
        pkg_security.require_role('OFFICER');

        IF p_amount IS NULL OR p_amount < 0 THEN
            RAISE_APPLICATION_ERROR(
                -20612, 'Invalid penalty amount'
            );
        END IF;

        IF TRIM(p_penalty_type) IS NULL THEN
            RAISE_APPLICATION_ERROR(
                -20613, 'Penalty type required'
            );
        END IF;

        SELECT z.district_id,
               r.suspect_fisherman_id,
               r.status,
               r.assigned_officer
        INTO v_district,
             v_fisherman,
             v_status,
             v_officer
        FROM illegal_fishing_reports r
        JOIN fishing_zones z
            ON r.zone_id = z.zone_id
        WHERE r.report_id = p_report_id
        FOR UPDATE OF r.status;

        pkg_security.require_district(v_district);

        IF v_status <> 'CONFIRMED'
           OR v_fisherman IS NULL
           OR NVL(v_officer, -1) <>
              pkg_security.get_current_user_id() THEN
            RAISE_APPLICATION_ERROR(
                -20614, 'Confirmed assigned report required'
            );
        END IF;

        SELECT COUNT(*)
        INTO v_count
        FROM penalties
        WHERE report_id = p_report_id
          AND status <> 'CANCELLED';

        IF v_count > 0 THEN
            RAISE_APPLICATION_ERROR(
                -20615, 'Penalty already exists'
            );
        END IF;

        INSERT INTO penalties (
            report_id,
            fisherman_id,
            issued_by,
            penalty_type,
            amount_rwf,
            issued_date,
            due_date,
            status
        )
        VALUES (
            p_report_id,
            v_fisherman,
            pkg_security.get_current_user_id(),
            'DEMO_' || SUBSTR(p_penalty_type, 1, 45),
            p_amount,
            SYSDATE,
            SYSDATE + 30,
            'PENDING'
        );

        DBMS_OUTPUT.PUT_LINE(
            'Demonstration penalty submitted'
        );

    END issue_penalty;


    -- Administrator reviews penalty
    PROCEDURE review_penalty(
        p_penalty_id NUMBER,
        p_decision VARCHAR2
    ) IS
    BEGIN
        pkg_security.require_role('ADMIN');

        IF p_decision IS NULL OR p_decision NOT IN (
            'APPROVED', 'CANCELLED'
        ) THEN
            RAISE_APPLICATION_ERROR(
                -20616, 'Invalid penalty decision'
            );
        END IF;

        UPDATE penalties
        SET status = p_decision
        WHERE penalty_id = p_penalty_id
          AND status = 'PENDING';

        IF SQL%ROWCOUNT = 0 THEN
            RAISE_APPLICATION_ERROR(
                -20617, 'Pending penalty not found'
            );
        END IF;

        DBMS_OUTPUT.PUT_LINE(
            'Penalty decision: ' || p_decision
        );

    END review_penalty;

END pkg_enforcement;
/

GRANT EXECUTE ON pkg_enforcement
TO KIVUGUARD_APP;