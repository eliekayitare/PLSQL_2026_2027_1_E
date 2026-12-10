/*
  Project : Youth Jobs Tracker
  Student : Keza Uluat Kendra (29083)
  Course  : INSY 8311 Database Development with PL/SQL
  File    : 08_demo_tests.sql
  Purpose : Test every user action, every business rule, roles, inactive accounts,
            triggers and the audit history (same order as the demo)
  Run as  : youth_jobs   (press F5 - lines that break a rule show an ORA-20xxx error on purpose)

  Users:  1 admin_eric (ADMIN)            2 officer_gasabo (officer, Gasabo)
          3 officer_rubavu (officer)      4 officer_musanze (officer, INACTIVE)
          5 analyst_grace (ANALYST)       6 seeker_patrick (job seeker, Rubavu)
          7 seeker_diane (job seeker, Gasabo)
          8 officer_gatsibo (officer, Gatsibo) - added below for the rule 5 live demo
*/

SET SERVEROUTPUT ON

INSERT INTO app_users (username, full_name, role_id, district_id, status)
SELECT 'officer_gatsibo', 'Eric Ndayisaba', r.role_id, d.district_id, 'ACTIVE'
FROM roles r, districts d
WHERE r.role_name = 'DISTRICT_OFFICER' AND d.district_name = 'Gatsibo';
COMMIT;

PROMPT ===== 1. Officer creates programs in his own district (works) =====
EXEC pkg_youth.create_program(2, 'Gasabo', 'Tailoring training', 1);
EXEC pkg_youth.create_program(3, 'Rubavu', 'Mechanics training', 20);
EXEC pkg_youth.create_program(8, 'Gatsibo', 'Modern farming skills', 25);

PROMPT ===== 2. Rule 4: officer tries another district (blocked) =====
EXEC pkg_youth.create_program(2, 'Rubavu', 'Mechanics training', 20);

PROMPT ===== 3. Inactive account (blocked) =====
EXEC pkg_youth.create_program(4, 'Musanze', 'ICT basics', 30);

PROMPT ===== 4. Wrong role: a job seeker tries to create a program (blocked) =====
EXEC pkg_youth.create_program(7, 'Gasabo', 'My program', 10);

PROMPT ===== 5. Places must be greater than 0 (blocked) =====
EXEC pkg_youth.create_program(2, 'Gasabo', 'Empty program', 0);

PROMPT ===== 6. Job seeker enrolls - trigger adds 1 place and sets FULL =====
EXEC pkg_youth.enroll(7, 1);

PROMPT ===== 7. Enroll again in a FULL program (blocked) =====
EXEC pkg_youth.enroll(7, 1);

PROMPT ===== 8. Job seeker tries a program in another district (blocked) =====
EXEC pkg_youth.enroll(6, 3);

PROMPT ===== 9. Job seeker joins a program in his district (works) =====
EXEC pkg_youth.enroll(6, 2);

PROMPT ===== 10. Same seeker enrolls twice (blocked) =====
EXEC pkg_youth.enroll(6, 2);

PROMPT ===== 11. Rule 6: try to delete survey data (blocked by trigger) =====
DELETE FROM persons WHERE ROWNUM = 1;

PROMPT ===== 12. Admin deactivates a user, then that user is stopped =====
EXEC pkg_youth.set_user_status(1, 'seeker_patrick', 'INACTIVE');
EXEC pkg_youth.show_my_district(6);
EXEC pkg_youth.set_user_status(1, 'seeker_patrick', 'ACTIVE');

PROMPT ===== 13. Officer closes a program =====
EXEC pkg_youth.close_program(3, 2);
EXEC pkg_youth.close_program(3, 2);

PROMPT ===== 14. Reports =====
EXEC pkg_youth.show_programs(6);
EXEC pkg_youth.show_my_district(7);
EXEC pkg_youth.show_district_report(5);

PROMPT ===== 15. History (who, what, when) =====
SELECT TO_CHAR(changed_at, 'DD-MON HH24:MI:SS') AS changed_at, changed_by, action, table_name, record_id, old_value, new_value
FROM audit_log
ORDER BY audit_id;
