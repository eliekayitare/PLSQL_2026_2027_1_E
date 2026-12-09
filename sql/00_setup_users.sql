-- =====================================================================
-- 00_setup_users.sql
-- Road Safety and Accident Analysis Management System (RSAMS)
-- Student: Jarwin Worquie Monboe (26233)
--
-- RUN AS: SYSTEM, connected to the pluggable database XEPDB1
--         (e.g. sqlplus system@localhost:1521/XEPDB1)
--
-- Creates three database accounts (no passwords are hard-coded, you are
-- prompted for them):
--   RSAMS      owner of every table, package, trigger and view
--   RSAMS_APP  used by the website: may ONLY execute the PL/SQL packages
--   RSAMS_AI   used by the chatbot: may ONLY select from read-only AI views
-- and the directory object the external (staging) tables read CSVs from.
-- =====================================================================
SET VERIFY OFF
WHENEVER SQLERROR CONTINUE

ACCEPT owner_pw PROMPT 'Password for RSAMS (owner): ' HIDE
ACCEPT app_pw   PROMPT 'Password for RSAMS_APP (website): ' HIDE
ACCEPT ai_pw    PROMPT 'Password for RSAMS_AI (chatbot, read-only): ' HIDE
ACCEPT data_dir DEFAULT 'C:\rsams_data' PROMPT 'Folder holding the 3 CSV files [C:\rsams_data]: '

-- Clean re-run support
BEGIN EXECUTE IMMEDIATE 'DROP USER rsams_ai CASCADE';  EXCEPTION WHEN OTHERS THEN NULL; END;
/
BEGIN EXECUTE IMMEDIATE 'DROP USER rsams_app CASCADE'; EXCEPTION WHEN OTHERS THEN NULL; END;
/
BEGIN EXECUTE IMMEDIATE 'DROP USER rsams CASCADE';     EXCEPTION WHEN OTHERS THEN NULL; END;
/

WHENEVER SQLERROR EXIT SQL.SQLCODE

CREATE USER rsams IDENTIFIED BY "&owner_pw"
  DEFAULT TABLESPACE users QUOTA UNLIMITED ON users;
GRANT CREATE SESSION, CREATE TABLE, CREATE VIEW, CREATE SEQUENCE,
      CREATE PROCEDURE, CREATE TRIGGER, CREATE TYPE, CREATE SYNONYM TO rsams;

CREATE USER rsams_app IDENTIFIED BY "&app_pw";
GRANT CREATE SESSION, CREATE SYNONYM TO rsams_app;

CREATE USER rsams_ai IDENTIFIED BY "&ai_pw";
GRANT CREATE SESSION, CREATE SYNONYM TO rsams_ai;

-- Directory object for the external tables (staging layer)
CREATE OR REPLACE DIRECTORY rsams_data_dir AS '&data_dir';
GRANT READ, WRITE ON DIRECTORY rsams_data_dir TO rsams;

PROMPT
PROMPT Users RSAMS, RSAMS_APP, RSAMS_AI and directory RSAMS_DATA_DIR created.
PROMPT Next: connect as RSAMS and run sql/run_all.sql
