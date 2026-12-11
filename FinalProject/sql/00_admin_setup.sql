-- =====================================================================
-- Script  : 00_admin_setup.sql
-- Project : CineRate - movie rating and recommendation system
-- Student : BARAHIRA SHIMWA ORGAN   ID: 28993
-- Course  : INSY 8311 - Database Development with PL/SQL & Big Data Analytics
-- Run as  : SYSTEM, connected to XEPDB1 (SQL Developer, Run Script F5)
-- Purpose : creates the project schema CINERATE, the read-only user
--           AI_READER, and the DIRECTORY that points to the MovieLens files.
-- Passwords are typed at the prompt. They are never written in a file.
-- Safe to run again: existing users are kept, grants are repeated.
-- =====================================================================
SET DEFINE ON
SET VERIFY OFF
SET SERVEROUTPUT ON

ACCEPT cine_pw CHAR PROMPT 'Password for user CINERATE: ' HIDE
ACCEPT ai_pw   CHAR PROMPT 'Password for user AI_READER: ' HIDE
ACCEPT ml_path CHAR DEFAULT '/opt/oracle/ml100k' PROMPT 'Folder with the MovieLens files, as seen by the database server [/opt/oracle/ml100k]: '

-- 1. Project schema (ORA-01920 = user already exists -> ignored)
BEGIN
  EXECUTE IMMEDIATE 'CREATE USER cinerate IDENTIFIED BY "&cine_pw" '
                 || 'DEFAULT TABLESPACE users QUOTA UNLIMITED ON users';
EXCEPTION
  WHEN OTHERS THEN
    IF SQLCODE != -1920 THEN RAISE; END IF;
    DBMS_OUTPUT.PUT_LINE('User CINERATE already exists: kept.');
END;
/

GRANT CREATE SESSION, CREATE TABLE, CREATE VIEW, CREATE SEQUENCE,
      CREATE PROCEDURE, CREATE TRIGGER, CREATE TYPE TO cinerate;

-- 2. Read-only user for the "Ask your system" feature.
--    It gets CREATE SESSION only; script 07 grants it SELECT on the v_ai_* views.
BEGIN
  EXECUTE IMMEDIATE 'CREATE USER ai_reader IDENTIFIED BY "&ai_pw" '
                 || 'DEFAULT TABLESPACE users';
EXCEPTION
  WHEN OTHERS THEN
    IF SQLCODE != -1920 THEN RAISE; END IF;
    DBMS_OUTPUT.PUT_LINE('User AI_READER already exists: kept.');
END;
/
GRANT CREATE SESSION TO ai_reader;

-- 3. Directory with the raw MovieLens 100K files (external tables read it)
CREATE OR REPLACE DIRECTORY ml_dir AS '&ml_path';
GRANT READ ON DIRECTORY ml_dir TO cinerate;

PROMPT === Check: the two users exist ===
SELECT username, account_status FROM dba_users
 WHERE username IN ('CINERATE', 'AI_READER') ORDER BY username;
