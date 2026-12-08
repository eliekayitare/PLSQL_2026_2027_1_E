-- Migration for a database installed before phase 4 (run ONCE, as URUGO).
-- A fresh install does not need it: the CREATE scripts already contain these changes.
-- Run from the db folder:  sqlplus urugo@localhost:1521/XEPDB1 '@migrate/phase4_01_columns.sql'
WHENEVER SQLERROR EXIT FAILURE ROLLBACK
SET FEEDBACK ON

-- D11: real consumption per adult equivalent (Jan 2024 prices), filled by the next import
ALTER TABLE household ADD (
  real_cons_ae NUMBER(14,2) CONSTRAINT chk_household_real_cons CHECK (real_cons_ae > 0)
);

-- D9: sanitation kept apart from water; D11: capacity to pay (can be negative)
-- VULNERABILITY_ASSESSMENT is still empty, so a NOT NULL column can be added directly
ALTER TABLE vulnerability_assessment ADD (
  sanitation_gap      NUMBER(1) NOT NULL CONSTRAINT chk_vuln_sanitation CHECK (sanitation_gap IN (0,1)),
  capacity_to_pay_rwf NUMBER(14,2)
);

-- D11: the food poverty line, and the threshold now refers to capacity to pay
INSERT INTO scenario_parameter (param_name, param_value, unit, source_note, is_assumption)
VALUES ('FOOD_POVERTY_LINE_AE', 356432, 'RWF/adult eq/year',
        'NISR EICV7 extreme (food) poverty line, January 2024 prices (Extreme_line, poverty file)', 'N');
UPDATE scenario_parameter
   SET source_note = 'Mutuelle contribution above 5% of capacity to pay = cannot afford (assumption)'
 WHERE param_name = 'AFFORDABILITY_THRESHOLD' AND scenario_id IS NULL;
COMMIT;

SELECT param_name, param_value FROM scenario_parameter WHERE scenario_id IS NULL ORDER BY param_name;
EXIT
