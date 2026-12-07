-- Step 6F Part B: grant password hashing access.
-- Run as SYS (SYSDBA) in XEPDB1 using F5.
SET SERVEROUTPUT ON
WHENEVER SQLERROR EXIT SQL.SQLCODE

BEGIN
    IF USER <> 'SYS' OR SYS_CONTEXT('USERENV', 'CON_NAME') <> 'XEPDB1' THEN
        RAISE_APPLICATION_ERROR(-20001, 'Connect as SYSDBA in XEPDB1.');
    END IF;
END;
/

-- Give only the permission needed for password hashing.
GRANT EXECUTE ON SYS.DBMS_CRYPTO TO HEHE_RW;

-- Verify the direct grant.
SELECT grantee, owner, table_name, privilege
FROM dba_tab_privs
WHERE grantee = 'HEHE_RW'
  AND owner = 'SYS'
  AND table_name = 'DBMS_CRYPTO'
  AND privilege = 'EXECUTE';
