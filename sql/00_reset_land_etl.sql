WHENEVER SQLERROR EXIT SQL.SQLCODE ROLLBACK
SET SERVEROUTPUT ON SIZE UNLIMITED

-- DESTRUCTIVE: rerunning this script removes land/ETL data loaded since the last reset.
-- It is limited to the approved LECTURER allowlist; unrelated tables are preserved.
DECLARE
BEGIN
    IF SYS_CONTEXT('USERENV', 'SESSION_USER') <> 'SYS' THEN
        RAISE_APPLICATION_ERROR(-20020,
            'Run this destructive reset as SYSDBA.');
    END IF;
END;
/

ALTER SESSION SET CONTAINER = XEPDB1;

DECLARE
    TYPE t_table_names IS TABLE OF VARCHAR2(30);
    l_table_names t_table_names := t_table_names(
        'LAND_CLAIM_DETAILS',
        'DISPUTES',
        'LAND_TRANSACTIONS',
        'REGISTRATION_APPLICATIONS',
        'LAND_RIGHTS',
        'AWARENESS_NOTICES',
        'PREDICTIONS',
        'SYSTEM_PARAMETERS',
        'AUDIT_LOG',
        'LAND_PARCELS',
        'USER_ROLES',
        'SECTORS',
        'DISTRICTS',
        'LAND_RIGHT_TYPES',
        'ROLES',
        'USERS',
        'PROVINCES',
        'STG_RAW_LAND_DATA',
        'ETL_REJECT_LOG',
        'STG_ADMIN_AREAS',
        'STG_LAND_PARCELS',
        'STG_USERS'
    );

    PROCEDURE drop_table_if_present(p_table_name IN VARCHAR2) IS
    BEGIN
        EXECUTE IMMEDIATE
            'DROP TABLE LECTURER.' ||
            DBMS_ASSERT.SIMPLE_SQL_NAME(p_table_name) ||
            ' CASCADE CONSTRAINTS PURGE';
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE <> -942 THEN
                RAISE;
            END IF;
    END;
BEGIN
    BEGIN
        EXECUTE IMMEDIATE 'DROP PROCEDURE LECTURER.LOAD_RAW_LAND_DATA';
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE <> -4043 THEN
                RAISE;
            END IF;
    END;

    BEGIN
        EXECUTE IMMEDIATE 'DROP TABLE LECTURER.EXT_RAW_LAND_DATA';
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE <> -942 THEN
                RAISE;
            END IF;
    END;

    FOR i IN 1 .. l_table_names.COUNT LOOP
        drop_table_if_present(l_table_names(i));
    END LOOP;

    DBMS_OUTPUT.PUT_LINE(
        'Approved land-registry and ETL objects removed from LECTURER.');
    DBMS_OUTPUT.PUT_LINE(
        'Unrelated LECTURER tables and the LAND_REGISTRY schema were preserved.');
END;
/
