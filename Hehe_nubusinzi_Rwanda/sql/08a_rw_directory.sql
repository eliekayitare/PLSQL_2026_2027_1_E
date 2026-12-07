-- Step 6D (part 1). Run as SYSTEM in XEPDB1, using F5.
WHENEVER SQLERROR EXIT SQL.SQLCODE
BEGIN
    IF USER <> 'SYSTEM' OR SYS_CONTEXT('USERENV','CON_NAME') <> 'XEPDB1' THEN
        RAISE_APPLICATION_ERROR(-20001, 'Connect as SYSTEM in XEPDB1.');
    END IF;
END;
/
CREATE OR REPLACE DIRECTORY hehe_rw_data_dir AS
    'D:\PLSQL_2026_2027_1_E\Hehe_nubusinzi_Rwanda\data';
GRANT READ ON DIRECTORY hehe_rw_data_dir TO hehe_rw;
SELECT directory_name, directory_path FROM dba_directories
WHERE directory_name = 'HEHE_RW_DATA_DIR';
