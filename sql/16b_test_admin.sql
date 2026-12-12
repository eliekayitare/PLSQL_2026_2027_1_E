-- 16b_test_admin.sql  (run with F5 in wildlife_owner)
SET SERVEROUTPUT ON

-- 1. ranger1 tries to deactivate a user -> BLOCKED (not permitted)
BEGIN
  pkg_admin_actions.deactivate_user('ranger1', 'guide1');
  DBMS_OUTPUT.PUT_LINE('1 ranger deactivates: ALLOWED (unexpected)');
EXCEPTION WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('1 ranger deactivates: BLOCKED - ' || SQLERRM);
END;
/
-- 2. admin1 deactivates himself -> BLOCKED Rule R9
BEGIN
  pkg_admin_actions.deactivate_user('admin1', 'admin1');
  DBMS_OUTPUT.PUT_LINE('2 self deactivate: ALLOWED (unexpected)');
EXCEPTION WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('2 self deactivate: BLOCKED - ' || SQLERRM);
END;
/
-- 3. admin1 deactivates guide1 -> ALLOWED, audit row written (rolled back after)
BEGIN
  pkg_admin_actions.deactivate_user('admin1', 'guide1', FALSE);
  pkg_admin_actions.show_audit('admin1', 1);
  -- 4. the deactivated guide1 is now blocked everywhere
  BEGIN
    pkg_admin_actions.list_alerts('guide1');
  EXCEPTION WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('4 inactive guide1: BLOCKED - ' || SQLERRM);
  END;
  ROLLBACK;
  DBMS_OUTPUT.PUT_LINE('Rolled back: guide1 is ACTIVE again');
END;
/
-- 5. open alerts, then ranger1 acknowledges one that is in a park he does not manage (if any)
BEGIN
  pkg_admin_actions.list_alerts('admin1');
END;
/
BEGIN
  pkg_admin_actions.acknowledge_alert('admin1', 999999, FALSE);
EXCEPTION WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('5 missing alert: BLOCKED - ' || SQLERRM);
END;
/
SELECT username, status FROM app_users ORDER BY user_id;
