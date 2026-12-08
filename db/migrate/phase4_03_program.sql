-- Phase 4.2: the programme that scenarios allocate (a fresh install gets it from the seed).
-- Run ONCE, as URUGO, from the db folder:  sqlplus urugo@localhost:1521/XEPDB1 '@migrate/phase4_03_program.sql'
WHENEVER SQLERROR EXIT FAILURE ROLLBACK
INSERT INTO government_program (code, name, eicv_module)
VALUES ('DISTRICT_SERVICES', 'District service budget: health, education, water', NULL);
COMMIT;
SELECT COUNT(*) AS programmes FROM government_program;
EXIT
