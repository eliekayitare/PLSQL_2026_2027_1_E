-- Phase 5 migration (run ONCE on the existing database, AFTER install_triggers.sql, so the
-- history trigger records this change too). Decision D15 (assumption, not an official figure):
-- the district service programme gets 50,000,000,000 RWF. Trigger T4 takes each APPROVED
-- scenario from it, so the money already approved is subtracted here.
-- Run as URUGO from the db folder:  sqlplus urugo@localhost:1521/XEPDB1 '@migrate/phase5_01_program_budget.sql'
SET FEEDBACK ON LINESIZE 150
UPDATE government_program g
   SET g.total_budget    = 50000000000,
       g.remaining_funds = 50000000000 - (SELECT NVL(SUM(s.total_budget), 0)
                                            FROM policy_scenario s
                                           WHERE s.program_id = g.program_id AND s.status = 'APPROVED')
 WHERE g.code = 'DISTRICT_SERVICES';
COMMIT;
COLUMN total_budget    FORMAT 999,999,999,990
COLUMN remaining_funds FORMAT 999,999,999,990
SELECT code, total_budget, remaining_funds FROM government_program WHERE code = 'DISTRICT_SERVICES';
SELECT action, record_key, old_value, new_value FROM audit_log
 WHERE table_name = 'GOVERNMENT_PROGRAM' ORDER BY audit_id DESC FETCH FIRST 1 ROW ONLY;
EXIT
