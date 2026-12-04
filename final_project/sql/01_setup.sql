-- =============================================================
-- Final Project | Phase 1 : setup
-- Author : Keza Edwina | ID: 28073
-- =============================================================
-- Project : Global Earthquake Monitoring and Alert System
-- Run as  : SYSDBA (sqlplus / as sysdba), container XEPDB1
-- Purpose : create the project user and the directory for the CSV
-- Note    : the real password is not stored in this file
-- =============================================================

ALTER SESSION SET CONTAINER = XEPDB1;

-- 1. Project user
CREATE USER quake_owner IDENTIFIED BY "<choose_a_password>"
  DEFAULT TABLESPACE USERS
  QUOTA UNLIMITED ON USERS;

-- 2. Privileges the project needs
GRANT CREATE SESSION, CREATE TABLE, CREATE VIEW, CREATE SEQUENCE,
      CREATE PROCEDURE, CREATE TRIGGER, CREATE TYPE TO quake_owner;

-- 3. Directory pointing to the folder that holds earthquakes.csv
CREATE OR REPLACE DIRECTORY quake_data_dir AS 'C:\quake_data';
GRANT READ, WRITE ON DIRECTORY quake_data_dir TO quake_owner;

-- 4. Verify
SELECT username, account_status FROM dba_users WHERE username = 'QUAKE_OWNER';
SELECT directory_name, directory_path FROM dba_directories WHERE directory_name = 'QUAKE_DATA_DIR';