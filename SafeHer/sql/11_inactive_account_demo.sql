-- ======================================================================================================================
-- SafeHer | 11_inactive_account_demo.sql
-- PURPOSE: Show that an inactive account is stopped inside PL/SQL, and the same user passes when ACTIVE again.
-- EXPECTED: ERROR must stop with a clear message.

-- AUTHOR: Munyemana Umuhoza Delice Christella | ID: 28208
-- ======================================================================================================================

SET SERVEROUTPUT ON SIZE UNLIMITED

DECLARE
  c_code VARCHAR2(20);

  PROCEDURE say(p_text IN VARCHAR2) IS
  BEGIN
    DBMS_OUTPUT.PUT_LINE(p_text);
  END say;

  FUNCTION get_uid(p_name IN VARCHAR2) RETURN NUMBER IS
    v NUMBER;
  BEGIN
    SELECT user_id INTO v FROM app_users WHERE username = p_name;
    RETURN v;
  END get_uid;
BEGIN
  say('=== 11A. EXPECTED: ERROR. old_admin is an INACTIVE account ===');
  BEGIN
    safeher_case_pkg.submit_report(get_uid('old_admin'), 'SURVIVOR', 'WEB', 'Gasabo',
                                   'N', 'N', 'N', 'N', 'N', c_code);
  EXCEPTION WHEN OTHERS THEN say('   -> ' || SQLERRM);
  END;

  say('=== 11B. EXPECTED: ERROR. reporter1 is made INACTIVE, then tries to submit a report ===');
  UPDATE app_users SET status = 'INACTIVE' WHERE username = 'reporter1';
  COMMIT;
  BEGIN
    safeher_case_pkg.submit_report(get_uid('reporter1'), 'SURVIVOR', 'WEB', 'Gasabo',
                                   'N', 'N', 'N', 'N', 'N', c_code);
  EXCEPTION WHEN OTHERS THEN say('   -> ' || SQLERRM);
  END;

  say('=== 11C. reporter1 is ACTIVE again: the same action now passes ===');
  
  UPDATE app_users SET status = 'ACTIVE' WHERE username = 'reporter1';
  COMMIT;
  BEGIN
    safeher_case_pkg.submit_report(get_uid('reporter1'), 'SURVIVOR', 'WEB', 'Gasabo',
                                   'N', 'N', 'N', 'N', 'N', c_code);
    say('   OK: report accepted, case code ' || c_code);
  EXCEPTION WHEN OTHERS THEN say('   -> ' || SQLERRM);
  END;
END;
/


SELECT action, table_name, COUNT(*) AS how_many
FROM audit_log
GROUP BY action, table_name
ORDER BY action, table_name;

SELECT username, status FROM app_users ORDER BY user_id;