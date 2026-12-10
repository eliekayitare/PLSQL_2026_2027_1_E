-- =====================================================================
-- AeroState: 00_setup_user.sql
-- Run ONCE as SYSTEM, connected to the pluggable database XEPDB1.
-- Creates the AEROSTATE schema owner and the folder (directory object)
-- Oracle will read the CSV from.
-- =====================================================================

-- 1. Make sure we are in the pluggable database (not the root CDB$ROOT)
ALTER SESSION SET CONTAINER = XEPDB1;

-- 2. Schema owner (change the password!)
CREATE USER aerostate IDENTIFIED BY "<your_password>"
  DEFAULT TABLESPACE users
  TEMPORARY TABLESPACE temp
  QUOTA UNLIMITED ON users;

-- 3. Privileges the project needs
GRANT CREATE SESSION,
      CREATE TABLE,
      CREATE VIEW,
      CREATE SEQUENCE,
      CREATE PROCEDURE,
      CREATE TRIGGER,
      CREATE TYPE,
      CREATE SYNONYM,
      CREATE JOB
   TO aerostate;

-- 4. Folder for the raw CSV (create C:\aerostate_data on your PC first
--    and copy flight_delays_2025_01.csv into it)
CREATE OR REPLACE DIRECTORY aerostate_data AS 'C:\aerostate_data';
GRANT READ, WRITE ON DIRECTORY aerostate_data TO aerostate;

-- 5. Check
SELECT username, account_status FROM dba_users WHERE username = 'AEROSTATE';
