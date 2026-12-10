-- UHIS menu: Option B without typing procedure names. Run as URUGO_API from the db folder:
--   PowerShell:  sqlplus urugo_api@localhost:1521/XEPDB1 '@uhis.sql'
--   SQL> prompt: @uhis.sql
-- Logs in once (password hidden, never stored), then shows a numbered menu until 0 = exit.
-- Every action calls PKG_UHIS_CLI, so the role checks and business rules in the database
-- still decide what is allowed: the menu shows every option to every role on purpose.
--
-- Why the menu line is repeated below: SQL*Plus has no loop, and a script calling itself
-- can only be nested 20 deep (SP2-0309). Each line runs the menu ONCE and comes back here,
-- so the nesting never grows: 60 lines = up to 60 actions in one session.
SET SERVEROUTPUT ON SIZE UNLIMITED FORMAT WRAPPED
SET VERIFY OFF FEEDBACK OFF HEADING OFF PAGESIZE 0 LINESIZE 200 TRIMOUT ON TAB OFF
PROMPT
PROMPT ===================== URUGO-HIS (UHIS) =====================
ACCEPT uhis_user CHAR PROMPT 'Username: '
ACCEPT uhis_pw   CHAR PROMPT 'Password: ' HIDE
EXEC pkg_uhis_cli.login(q'[&uhis_user]', q'[&uhis_pw]')
UNDEFINE uhis_pw
-- stop here if the login failed (the CLI printed the reason)
WHENEVER SQLERROR EXIT
BEGIN
  IF pkg_uhis_api.current_username IS NULL THEN
    RAISE_APPLICATION_ERROR(-20000, 'Login failed: menu closed');
  END IF;
END;
/
WHENEVER SQLERROR CONTINUE
@@menu/menu.sql
@@menu/menu.sql
@@menu/menu.sql
@@menu/menu.sql
@@menu/menu.sql
@@menu/menu.sql
@@menu/menu.sql
@@menu/menu.sql
@@menu/menu.sql
@@menu/menu.sql
@@menu/menu.sql
@@menu/menu.sql
@@menu/menu.sql
@@menu/menu.sql
@@menu/menu.sql
@@menu/menu.sql
@@menu/menu.sql
@@menu/menu.sql
@@menu/menu.sql
@@menu/menu.sql
@@menu/menu.sql
@@menu/menu.sql
@@menu/menu.sql
@@menu/menu.sql
@@menu/menu.sql
@@menu/menu.sql
@@menu/menu.sql
@@menu/menu.sql
@@menu/menu.sql
@@menu/menu.sql
@@menu/menu.sql
@@menu/menu.sql
@@menu/menu.sql
@@menu/menu.sql
@@menu/menu.sql
@@menu/menu.sql
@@menu/menu.sql
@@menu/menu.sql
@@menu/menu.sql
@@menu/menu.sql
@@menu/menu.sql
@@menu/menu.sql
@@menu/menu.sql
@@menu/menu.sql
@@menu/menu.sql
@@menu/menu.sql
@@menu/menu.sql
@@menu/menu.sql
@@menu/menu.sql
@@menu/menu.sql
@@menu/menu.sql
@@menu/menu.sql
@@menu/menu.sql
@@menu/menu.sql
@@menu/menu.sql
@@menu/menu.sql
@@menu/menu.sql
@@menu/menu.sql
@@menu/menu.sql
@@menu/menu.sql
PROMPT 60 actions reached: log in again with @uhis.sql
@@menu/m_exit.sql
