-- UHIS phase 0.4: schemas, grants, directory objects
-- Run as SYS:   sqlplus / as sysdba @db/00_setup/01_users.sql
-- Database: Oracle XE 21c, pluggable database XEPDB1.
-- Passwords are typed in at run time and never stored in this file.

WHENEVER SQLERROR EXIT FAILURE
ALTER SESSION SET CONTAINER = XEPDB1;

ACCEPT urugo_pw     CHAR PROMPT 'Password for URUGO: '     HIDE
ACCEPT urugo_api_pw CHAR PROMPT 'Password for URUGO_API: ' HIDE

-- Data owner: tables, packages, triggers
CREATE USER urugo     IDENTIFIED BY "&urugo_pw"     DEFAULT TABLESPACE users QUOTA UNLIMITED ON users;
-- API layer: views and wrappers used by ORDS/Electron, and the Ollama calls
CREATE USER urugo_api IDENTIFIED BY "&urugo_api_pw" DEFAULT TABLESPACE users QUOTA UNLIMITED ON users;

GRANT CREATE SESSION, CREATE TABLE, CREATE VIEW, CREATE SEQUENCE,
      CREATE PROCEDURE, CREATE TRIGGER, CREATE TYPE, CREATE SYNONYM, CREATE JOB TO urugo;   -- JOB: phase 9 auto load
GRANT CREATE SESSION, CREATE VIEW, CREATE PROCEDURE, CREATE SYNONYM TO urugo_api;

GRANT EXECUTE ON SYS.UTL_HTTP TO urugo_api;

-- Folders on this PC used by external tables and the Excel import
CREATE OR REPLACE DIRECTORY uhis_data_dir   AS 'C:\uhis\data';
CREATE OR REPLACE DIRECTORY uhis_import_dir AS 'C:\uhis\import';
GRANT READ, WRITE ON DIRECTORY uhis_data_dir   TO urugo;
GRANT READ, WRITE ON DIRECTORY uhis_import_dir TO urugo, urugo_api;

PROMPT Users URUGO and URUGO_API created in XEPDB1.
EXIT
