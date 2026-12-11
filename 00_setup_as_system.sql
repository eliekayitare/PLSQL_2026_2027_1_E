-- Run as SYSTEM on the target PDB (e.g. FREEPDB1 or XEPDB1).

-- Project owner
CREATE USER eq_app IDENTIFIED BY "Root.123"
    DEFAULT TABLESPACE users
    QUOTA UNLIMITED ON users;

GRANT CREATE SESSION, CREATE TABLE, CREATE VIEW, CREATE PROCEDURE,
      CREATE TRIGGER, CREATE SEQUENCE, CREATE TYPE,
      CREATE MATERIALIZED VIEW
TO eq_app;

-- Read-only user (only granted SELECT on views later)
CREATE USER eq_reader IDENTIFIED BY "Root.123";
GRANT CREATE SESSION TO eq_reader;

-- Directory for earthquakes_all.csv (update path if needed)
CREATE OR REPLACE DIRECTORY eq_dir AS 'C:\eqdata';
GRANT READ, WRITE ON DIRECTORY eq_dir TO eq_app;
-- WRITE is required for Oracle's .log and .bad files when reading the external table
SELECT COUNT(*) FROM stg_eq_ext;