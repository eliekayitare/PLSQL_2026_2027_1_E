-- Completes phase4_01_columns.sql, whose parameter INSERT failed (ORA-12899: the unit text
-- was 25 characters, the column holds 20). The ALTER TABLE part had already been applied,
-- because DDL commits on its own. Run ONCE, as URUGO, from the db folder:
--   sqlplus urugo@localhost:1521/XEPDB1 '@migrate/phase4_02_parameter.sql'
WHENEVER SQLERROR EXIT FAILURE ROLLBACK
SET FEEDBACK ON
INSERT INTO scenario_parameter (param_name, param_value, unit, source_note, is_assumption)
VALUES ('FOOD_POVERTY_LINE_AE', 356432, 'RWF/adult eq/year',
        'NISR EICV7 extreme (food) poverty line, January 2024 prices (Extreme_line, poverty file)', 'N');
UPDATE scenario_parameter
   SET source_note = 'Mutuelle contribution above 5% of capacity to pay = cannot afford (assumption)'
 WHERE param_name = 'AFFORDABILITY_THRESHOLD' AND scenario_id IS NULL;
COMMIT;
SELECT COUNT(*) AS parameters FROM scenario_parameter WHERE scenario_id IS NULL;
EXIT
