-- Rollback for Phase 3 web sessions.
-- Execute as HEHE_RW in XEPDB1 only after restoring the previous package.
-- 1. Run sql/10f_rw_password_reset.sql to restore the prior package body.
-- 2. Run this script to remove only the Phase 3 session table and indexes.
SET SERVEROUTPUT ON
WHENEVER SQLERROR EXIT SQL.SQLCODE ROLLBACK
BEGIN
    IF SYS_CONTEXT('USERENV', 'SESSION_USER') <> 'HEHE_RW'
       OR UPPER(SYS_CONTEXT('USERENV', 'SERVICE_NAME')) NOT LIKE 'XEPDB1%' THEN
        RAISE_APPLICATION_ERROR(-20001, 'Connect as HEHE_RW in XEPDB1.');
    END IF;
END;
/

DROP TABLE rw_web_sessions PURGE;
BEGIN
    DBMS_OUTPUT.PUT_LINE('Phase 3 web session table removed. Existing APP_USERS data was not changed.');
END;
/
