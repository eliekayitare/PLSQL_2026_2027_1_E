-- Run once as HEHE_SYS (SYSDBA) in XEPDB1 using F5.
SET SERVEROUTPUT ON
SET VERIFY OFF
WHENEVER SQLERROR EXIT SQL.SQLCODE ROLLBACK
BEGIN
    IF USER <> 'SYS' OR SYS_CONTEXT('USERENV', 'CON_NAME') <> 'XEPDB1' THEN
        RAISE_APPLICATION_ERROR(-20001, 'Connect as SYSDBA in XEPDB1.');
    END IF;
END;
/

-- Choose a unique password with letters, numbers and underscores only.
ACCEPT ai_pw CHAR PROMPT 'New AI database password: ' HIDE
CREATE USER hehe_rw_ai IDENTIFIED BY "&ai_pw";
UNDEFINE ai_pw
GRANT CREATE SESSION TO hehe_rw_ai;

-- Allow SELECT only on the eight approved views.
GRANT SELECT ON hehe_rw.vw_rw_district_stats TO hehe_rw_ai;
GRANT SELECT ON hehe_rw.vw_rw_age_stats TO hehe_rw_ai;
GRANT SELECT ON hehe_rw.vw_rw_gender_stats TO hehe_rw_ai;
GRANT SELECT ON hehe_rw.vw_rw_residence_stats TO hehe_rw_ai;
GRANT SELECT ON hehe_rw.vw_rw_history_stats TO hehe_rw_ai;
GRANT SELECT ON hehe_rw.vw_rw_weighted_stats TO hehe_rw_ai;
GRANT SELECT ON hehe_rw.vw_rw_ai_forecasts TO hehe_rw_ai;
GRANT SELECT ON hehe_rw.vw_rw_ai_alert_summary TO hehe_rw_ai;

SELECT privilege FROM dba_sys_privs WHERE grantee = 'HEHE_RW_AI';
SELECT owner, table_name, privilege FROM dba_tab_privs
WHERE grantee = 'HEHE_RW_AI' ORDER BY table_name;
SELECT COUNT(*) AS approved_view_grants FROM dba_tab_privs
WHERE grantee = 'HEHE_RW_AI' AND owner = 'HEHE_RW' AND privilege = 'SELECT';
SELECT COUNT(*) AS granted_roles FROM dba_role_privs WHERE grantee = 'HEHE_RW_AI';
