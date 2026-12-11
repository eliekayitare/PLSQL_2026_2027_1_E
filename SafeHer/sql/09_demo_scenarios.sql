-- ====================================================================================================================
-- SafeHer | 09_demo_scenarios.sql
-- PURPOSE: A story that shows every rule working and Steps marked. EXPECTED: ERROR must stop with a clear message.

-- AUTHOR: Munyemana Umuhoza Delice Christella | ID: 28208        
-- ======================================================================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED

DECLARE
  c_urgent VARCHAR2(20);
  c_normal VARCHAR2(20);
  c_third  VARCHAR2(20);

  FUNCTION get_uid(p_name IN VARCHAR2) RETURN NUMBER IS
    v NUMBER;
  BEGIN
    SELECT user_id INTO v FROM app_users WHERE username = p_name;
    RETURN v;
  END get_uid;
  
  PROCEDURE say(p IN VARCHAR2) IS
  BEGIN
    DBMS_OUTPUT.PUT_LINE(p);
  END say;
BEGIN
  say('=== 1. URGENT report: injury + threats + weapon (risk 70) ===');
  safeher_case_pkg.submit_report(get_uid('counsellor1'), 'SURVIVOR', 'IN_PERSON', 'Gasabo',
                                 'Y', 'N', 'Y', 'Y', 'N', c_urgent);

  say('=== 2. Normal report from a trusted person (repeated abuse only) ===');
  safeher_case_pkg.submit_report(get_uid('reporter1'), 'THIRD_PARTY', 'WEB', 'Kicukiro',
                                 'N', 'Y', 'N', 'N', 'N', c_normal);

  say('=== 3. EXPECTED: ERROR. An analyst tries to submit a report ===');
  BEGIN
    safeher_case_pkg.submit_report(get_uid('analyst1'), 'SURVIVOR', 'WEB', 'Gasabo',
                                   'N', 'N', 'N', 'N', 'N', c_third);
  EXCEPTION WHEN OTHERS THEN say('   -> ' || SQLERRM);
  END;

  say('=== 4. EXPECTED: ERROR. Refer a case that was never assessed (skipping steps) ===');
  BEGIN
    safeher_case_pkg.refer_case(get_uid('counsellor1'), c_normal);
  EXCEPTION WHEN OTHERS THEN say('   -> ' || SQLERRM);
  END;

  say('=== 5. The normal case follows the steps in order ===');
  safeher_case_pkg.assess_case(get_uid('counsellor1'), c_normal);
  safeher_case_pkg.complete_safety_check(get_uid('counsellor1'), c_normal);
  safeher_case_pkg.offer_support(get_uid('counsellor1'), c_normal);
  safeher_case_pkg.give_consent(get_uid('reporter1'), c_normal, 'POLICE');
  safeher_case_pkg.refer_case(get_uid('counsellor1'), c_normal);
  safeher_case_pkg.case_summary(get_uid('counsellor1'), c_normal);

  say('=== 6. Urgent case: consent is NOT required, but the safety checklist is ===');
  safeher_case_pkg.assess_case(get_uid('counsellor1'), c_urgent);
  safeher_case_pkg.offer_support(get_uid('counsellor1'), c_urgent);
  safeher_case_pkg.record_medical_care(get_uid('health1'), c_urgent, 'Injury treated');
  safeher_case_pkg.refer_case(get_uid('counsellor1'), c_urgent);
  say('   EXPECTED: ERROR. Investigation before the safety checklist');
  BEGIN
    safeher_case_pkg.open_investigation(get_uid('investigator1'), c_urgent);
  EXCEPTION WHEN OTHERS THEN say('   -> ' || SQLERRM);
  END;
  safeher_case_pkg.complete_safety_check(get_uid('counsellor1'), c_urgent);
  safeher_case_pkg.open_investigation(get_uid('investigator1'), c_urgent);

  say('=== 7. A third case: consent is needed, and consent can be withdrawn ===');
  safeher_case_pkg.submit_report(get_uid('reporter1'), 'SURVIVOR', 'SMS', 'Nyarugenge',
                                 'N', 'N', 'N', 'N', 'N', c_third);
  safeher_case_pkg.assess_case(get_uid('counsellor1'), c_third);
  safeher_case_pkg.complete_safety_check(get_uid('counsellor1'), c_third);
  safeher_case_pkg.offer_support(get_uid('counsellor1'), c_third);
  say('   EXPECTED: ERROR. Referral without any consent');
  BEGIN
    safeher_case_pkg.refer_case(get_uid('counsellor1'), c_third);
  EXCEPTION WHEN OTHERS THEN say('   -> ' || SQLERRM);
  END;
  safeher_case_pkg.give_consent(get_uid('reporter1'), c_third, 'COUNSELLING');
  safeher_case_pkg.refer_case(get_uid('counsellor1'), c_third);
  safeher_case_pkg.withdraw_consent(get_uid('reporter1'), c_third, 'COUNSELLING');
  say('   EXPECTED: ERROR. Investigation without consent for POLICE');
  BEGIN
    safeher_case_pkg.open_investigation(get_uid('investigator1'), c_third);
  EXCEPTION WHEN OTHERS THEN say('   -> ' || SQLERRM);
  END;

  say('=== 8. Late tasks: we move two deadlines into the past, then run the check ===');
  UPDATE case_tasks SET due_at = SYSTIMESTAMP - INTERVAL '1' HOUR
  WHERE  status = 'OPEN' AND ROWNUM <= 2;
  COMMIT;
  safeher_case_pkg.mark_overdue_tasks(get_uid('admin1'));

  say('=== 9. Close the urgent case ===');
  safeher_case_pkg.close_case(get_uid('investigator1'), c_urgent);
END;
/


SELECT alert_type, COUNT(*) AS how_many FROM alerts GROUP BY alert_type ORDER BY alert_type;
SELECT task_type, status, COUNT(*) AS how_many FROM case_tasks GROUP BY task_type, status ORDER BY task_type;
SELECT action, table_name, COUNT(*) AS how_many FROM audit_log GROUP BY action, table_name ORDER BY table_name, action;
SELECT case_code, status, risk_score, is_urgent, safety_checked FROM reports ORDER BY report_id;