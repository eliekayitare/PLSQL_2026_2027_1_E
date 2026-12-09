-- Phase 1 checks (run as URUGO after install.sql). Every line must say PASS.
SET SERVEROUTPUT ON FEEDBACK OFF
DECLARE
  n NUMBER;
  PROCEDURE check_it(p_name VARCHAR2, p_ok BOOLEAN, p_detail VARCHAR2) IS
  BEGIN
    DBMS_OUTPUT.PUT_LINE(RPAD(CASE WHEN p_ok THEN 'PASS' ELSE 'FAIL' END, 6)
                         || RPAD(p_name, 34) || p_detail);
  END;
BEGIN
  -- external tables (STG_*, phase 2) are listed in USER_TABLES too: count only real tables
  SELECT COUNT(*) INTO n FROM user_tables
   WHERE table_name NOT IN (SELECT table_name FROM user_external_tables);
  check_it('Tables created', n = 26, n || ' of 26');

  SELECT COUNT(*) INTO n FROM user_constraints WHERE constraint_type = 'P';
  check_it('Every table has a primary key', n = 26, n || ' primary keys');

  SELECT COUNT(*) INTO n FROM user_constraints WHERE constraint_type = 'R';
  check_it('Foreign keys', n > 0, n || ' foreign keys');

  SELECT COUNT(*) INTO n FROM user_constraints
  WHERE constraint_type = 'C' AND search_condition_vc NOT LIKE '%IS NOT NULL';
  check_it('Check constraints (business)', n > 0, n || ' check constraints');

  -- every foreign key column must lead an index, or deletes on the parent lock the child table
  SELECT COUNT(*) INTO n
  FROM user_cons_columns cc
  JOIN user_constraints c ON c.constraint_name = cc.constraint_name AND c.constraint_type = 'R'
  WHERE cc.position = 1
    AND NOT EXISTS (SELECT 1 FROM user_ind_columns ic
                    WHERE ic.table_name = cc.table_name
                      AND ic.column_name = cc.column_name
                      AND ic.column_position = 1);
  check_it('Every foreign key has an index', n = 0, n || ' without index');

  SELECT COUNT(*) INTO n FROM location WHERE location_type = 'PROVINCE';
  check_it('Provinces seeded', n = 5, n || ' of 5');
  SELECT COUNT(*) INTO n FROM location WHERE location_type = 'DISTRICT';
  check_it('Districts seeded', n = 30, n || ' of 30');
  SELECT COUNT(*) INTO n FROM service_category;
  check_it('Services seeded', n = 16, n || ' of 16');
  SELECT COUNT(*) INTO n FROM government_program;
  check_it('Programmes seeded', n = 9, n || ' of 9');
  SELECT COUNT(*) INTO n FROM scenario_parameter;
  check_it('Rule limits seeded', n = 9, n || ' of 9');

  SELECT COUNT(*) INTO n FROM user_tab_privs_made WHERE grantee = 'URUGO_API' AND type IN ('TABLE', 'VIEW');
  -- D20 (phase 7): no table or view is granted; URUGO_API may only EXECUTE the packages
  check_it('No table or view granted to URUGO_API (D20)', n = 0, n || ' grants');
END;
/
EXIT
