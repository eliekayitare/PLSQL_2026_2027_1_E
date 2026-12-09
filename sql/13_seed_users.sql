-- =====================================================================
-- 13_seed_users.sql  (run as RSAMS) - re-runnable
-- Creates the application users for the three roles. Passwords are
-- prompted / passed in (never stored in the repository).
-- Min 8 chars, letters and digits.
-- =====================================================================
SET SERVEROUTPUT ON
SET VERIFY OFF

DECLARE
  l_n PLS_INTEGER;
  PROCEDURE ensure_user (p_user VARCHAR2, p_name VARCHAR2, p_pw VARCHAR2, p_role VARCHAR2) IS
    l_c PLS_INTEGER;
  BEGIN
    SELECT COUNT(*) INTO l_c FROM app_users WHERE username = p_user;
    IF l_c = 0 THEN
      pkg_admin.create_user(p_user, p_name, p_user || '@rsams.local', p_pw, p_role);
    END IF;
  END;
BEGIN
  SELECT COUNT(*) INTO l_n FROM app_users;
  IF l_n = 0 THEN
    pkg_admin.bootstrap_admin('jmonboe', 'Jarwin Worquie Monboe', '&&admin_pw');
  END IF;
  pkg_security.login('jmonboe', '&&admin_pw');
  ensure_user('officer1', 'Aline Uwase',  '&&officer_pw', 'DATA_OFFICER');
  ensure_user('analyst1', 'Eric Mugisha', '&&analyst_pw', 'ANALYST');
  -- an extra analyst that is deactivated, to demonstrate Rule 6 (inactive accounts)
  ensure_user('analyst2', 'Grace Ineza',  '&&analyst_pw', 'ANALYST');
  pkg_admin.set_active('analyst2', 'N');
  pkg_admin.print_users;
  pkg_security.logout;
END;
/
