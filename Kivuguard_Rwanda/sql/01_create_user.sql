
-- ============================================
-- PROJECT: KIVUGUARD RWANDA
-- FILE: 01_create_user.sql
-- PURPOSE: Create project database user
-- EXECUTE AS: SYSTEM (XEPDB1)
-- ============================================

SET VERIFY OFF;

ACCEPT project_password CHAR PROMPT 'Enter new project password: ' HIDE

CREATE USER kivuguard
IDENTIFIED BY "kivuguard"
DEFAULT TABLESPACE users
TEMPORARY TABLESPACE temp
QUOTA UNLIMITED ON users;

UNDEFINE project_password;

GRANT CREATE SESSION TO kivuguard;
GRANT CREATE TABLE TO kivuguard;
GRANT CREATE VIEW TO kivuguard;
GRANT CREATE SEQUENCE TO kivuguard;
GRANT CREATE PROCEDURE TO kivuguard;
GRANT CREATE TRIGGER TO kivuguard;
GRANT CREATE TYPE TO kivuguard;
GRANT CREATE JOB TO kivuguard;

-- Verify the created user

SELECT username, account_status, default_tablespace
FROM dba_users
WHERE username = 'KIVUGUARD';
