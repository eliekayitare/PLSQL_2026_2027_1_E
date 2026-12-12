
-- ============================================================
-- PROJECT: DIGITAL VOTING AND ELECTION SYSTEM
-- FILE: 06_insert_application_roles.sql
-- PURPOSE: Insert the four application security roles
-- AUTHOR: Umuhoza Chanisse
-- STUDENT ID: 27769
-- ============================================================

SET SERVEROUTPUT ON;

DECLARE
    v_count NUMBER;

    PROCEDURE add_role(
        p_role_name  VARCHAR2,
        p_description VARCHAR2
    ) IS
        v_existing NUMBER;
    BEGIN
        SELECT COUNT(*)
        INTO v_existing
        FROM APP_ROLES
        WHERE UPPER(ROLE_NAME) = UPPER(p_role_name);

        IF v_existing = 0 THEN
            INSERT INTO APP_ROLES (
                ROLE_NAME,
                DESCRIPTION
            )
            VALUES (
                p_role_name,
                p_description
            );

            DBMS_OUTPUT.PUT_LINE(
                'Created role: ' || p_role_name
            );
        ELSE
            DBMS_OUTPUT.PUT_LINE(
                'Role already exists: ' || p_role_name
            );
        END IF;
    END add_role;

BEGIN
    add_role(
        'ADMIN',
        'Manages system configuration and user access.'
    );

    add_role(
        'ELECTION_OFFICER',
        'Manages voter registration and election operations.'
    );

    add_role(
        'VOTER',
        'Participates in eligible elections.'
    );

    add_role(
        'ANALYST',
        'Accesses authorized election reports and statistics.'
    );

    COMMIT;

    DBMS_OUTPUT.PUT_LINE(
        'Application roles setup completed.'
    );

EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK;
        DBMS_OUTPUT.PUT_LINE('ERROR: ' || SQLERRM);
        RAISE;
END;
/

-- Verify inserted roles
SELECT
    ROLE_ID,
    ROLE_NAME,
    DESCRIPTION
FROM APP_ROLES
ORDER BY ROLE_ID;

-- Verify total number of roles
SELECT COUNT(*) AS TOTAL_ROLES
FROM APP_ROLES;
