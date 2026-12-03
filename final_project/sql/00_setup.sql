-- ===========================================
-- SCRIPT  : 00_setup.sql
-- Phase   : 1 - project users and data directory
-- Run as  : SYSTEM (TEST connection)
-- WARNING : drops BIKEFLOW and BIKEFLOW_AI first if they still exist
-- Author  : Kavumbagu Nicolas | ID: 28289
-- ===========================================
SET SERVEROUTPUT ON

ALTER SESSION SET CONTAINER = XEPDB1;

-- remove any leftover copy
BEGIN
    FOR u IN (SELECT username FROM dba_users
              WHERE  username IN ('BIKEFLOW', 'BIKEFLOW_AI')) LOOP
        EXECUTE IMMEDIATE 'DROP USER ' || u.username || ' CASCADE';
        DBMS_OUTPUT.PUT_LINE('Dropped old user ' || u.username);
    END LOOP;
END;
/

-- project owner: least privilege, not DBA
CREATE USER bikeflow IDENTIFIED BY BikeFlow2026
    DEFAULT TABLESPACE users
    QUOTA UNLIMITED ON users;

GRANT CREATE SESSION, CREATE TABLE, CREATE VIEW, CREATE SEQUENCE,
      CREATE PROCEDURE, CREATE TRIGGER, CREATE TYPE TO bikeflow;

-- folder holding the two CSV files
CREATE OR REPLACE DIRECTORY bikeflow_dir AS 'C:\bikeflow\data';
GRANT READ, WRITE ON DIRECTORY bikeflow_dir TO bikeflow;

-- read-only account for the charts and the AI (Phase 8)
CREATE USER bikeflow_ai IDENTIFIED BY BikeFlowAI2026;
GRANT CREATE SESSION TO bikeflow_ai;

SELECT username, account_status
FROM   dba_users
WHERE  username IN ('BIKEFLOW', 'BIKEFLOW_AI')
ORDER  BY username;