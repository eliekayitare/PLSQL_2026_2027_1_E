-- =====================================================================
-- 13_seed_users.sql  (run as RSAMS)
-- Creates the application users for the three roles. Passwords are
-- prompted (never stored in the repository). Min 8 chars, letters+digits.
-- =====================================================================
SET SERVEROUTPUT ON
SET VERIFY OFF
ACCEPT admin_pw   PROMPT 'Password for admin  "jmonboe"  : ' HIDE
ACCEPT officer_pw PROMPT 'Password for officer "officer1": ' HIDE
ACCEPT analyst_pw PROMPT 'Password for analyst "analyst1": ' HIDE

BEGIN
  pkg_admin.bootstrap_admin('jmonboe', 'Jarwin Worquie Monboe', '&admin_pw');
  pkg_security.login('jmonboe', '&admin_pw');
  pkg_admin.create_user('officer1', 'Aline Uwase',     'officer1@rsams.local', '&officer_pw', 'DATA_OFFICER');
  pkg_admin.create_user('analyst1', 'Eric Mugisha',    'analyst1@rsams.local', '&analyst_pw', 'ANALYST');
  -- an extra analyst that is deactivated, to demonstrate Rule 6 (inactive accounts)
  pkg_admin.create_user('analyst2', 'Grace Ineza',     'analyst2@rsams.local', '&analyst_pw', 'ANALYST');
  pkg_admin.set_active('analyst2', 'N');
  pkg_admin.print_users;
  pkg_security.logout;
END;
/
