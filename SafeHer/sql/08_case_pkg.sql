-- ========================================================================================================================
-- SafeHer | 08_case_pkg.sql
-- PURPOSE: ONE procedure for each user action. Every procedure:
-- 1) checks the user (active? allowed role?) first, 2) does the work, 3) prints a clear result with DBMS_OUTPUT          

-- AUTHOR: Munyemana Umuhoza Delice Christella | ID: 28208
-- ==========================================================================================================================
CREATE OR REPLACE PACKAGE safeher_case_pkg AS
  
  e_case_not_found EXCEPTION;
  e_bad_input      EXCEPTION;
  e_consent_state  EXCEPTION;
  PRAGMA EXCEPTION_INIT(e_case_not_found, -20020);
  PRAGMA EXCEPTION_INIT(e_bad_input,      -20021);
  PRAGMA EXCEPTION_INIT(e_consent_state,  -20022);

  FUNCTION calc_risk_score(p_injury   IN CHAR, p_repeated IN CHAR,
                           p_threats  IN CHAR, p_weapon   IN CHAR,
                           p_child    IN CHAR) RETURN NUMBER;

  PROCEDURE submit_report(p_user_id       IN  NUMBER,
                          p_reporter_type IN  VARCHAR2,
                          p_channel       IN  VARCHAR2,
                          p_district      IN  VARCHAR2,
                          p_injury        IN  CHAR,
                          p_repeated      IN  CHAR,
                          p_threats       IN  CHAR,
                          p_weapon        IN  CHAR,
                          p_child         IN  CHAR,
                          p_case_code     OUT VARCHAR2);

  PROCEDURE give_consent          (p_user_id IN NUMBER, p_case_code IN VARCHAR2, p_share_with IN VARCHAR2);
  PROCEDURE withdraw_consent      (p_user_id IN NUMBER, p_case_code IN VARCHAR2, p_share_with IN VARCHAR2);
  PROCEDURE assess_case           (p_user_id IN NUMBER, p_case_code IN VARCHAR2);
  PROCEDURE complete_safety_check (p_user_id IN NUMBER, p_case_code IN VARCHAR2);
  PROCEDURE offer_support         (p_user_id IN NUMBER, p_case_code IN VARCHAR2);
  PROCEDURE record_medical_care   (p_user_id IN NUMBER, p_case_code IN VARCHAR2, p_note IN VARCHAR2);
  PROCEDURE refer_case            (p_user_id IN NUMBER, p_case_code IN VARCHAR2);
  PROCEDURE open_investigation    (p_user_id IN NUMBER, p_case_code IN VARCHAR2);
  PROCEDURE close_case            (p_user_id IN NUMBER, p_case_code IN VARCHAR2);
  PROCEDURE mark_overdue_tasks    (p_user_id IN NUMBER);
  PROCEDURE case_summary          (p_user_id IN NUMBER, p_case_code IN VARCHAR2);
END safeher_case_pkg;
/

CREATE OR REPLACE PACKAGE BODY safeher_case_pkg AS

  TYPE t_num_tab IS TABLE OF NUMBER;

  
  PROCEDURE start_action(p_user_id IN NUMBER, p_action IN VARCHAR2) IS
  BEGIN
    safeher_security_pkg.require_action(p_user_id, p_action);
    safeher_ctx_pkg.set_user(p_user_id);
  END start_action;

  FUNCTION get_report_id(p_case_code IN VARCHAR2) RETURN NUMBER IS
    l_id NUMBER;
  BEGIN
    SELECT report_id INTO l_id FROM reports WHERE case_code = p_case_code;
    RETURN l_id;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RAISE_APPLICATION_ERROR(-20020, 'Case ' || p_case_code || ' was not found.');
  END get_report_id;

  PROCEDURE check_flag(p_name IN VARCHAR2, p_value IN CHAR) IS
  BEGIN
    IF p_value IS NULL OR p_value NOT IN ('Y', 'N') THEN
      RAISE_APPLICATION_ERROR(-20021, p_name || ' must be Y or N.');
    END IF;
  END check_flag;

  PROCEDURE change_status(p_case_code IN VARCHAR2, p_new_status IN VARCHAR2) IS
    l_id NUMBER := get_report_id(p_case_code);
  BEGIN
    UPDATE reports SET status = p_new_status WHERE report_id = l_id; 
    COMMIT;
    DBMS_OUTPUT.PUT_LINE('OK: case ' || p_case_code || ' is now ' || p_new_status || '.');
  END change_status;

  
  FUNCTION calc_risk_score(p_injury IN CHAR, p_repeated IN CHAR, p_threats IN CHAR,
                           p_weapon IN CHAR, p_child IN CHAR) RETURN NUMBER IS
    l_score NUMBER := 0;
  BEGIN
    IF p_injury   = 'Y' THEN l_score := l_score + 25; END IF;
    IF p_repeated = 'Y' THEN l_score := l_score + 20; END IF;
    IF p_threats  = 'Y' THEN l_score := l_score + 20; END IF;
    IF p_weapon   = 'Y' THEN l_score := l_score + 25; END IF;
    IF p_child    = 'Y' THEN l_score := l_score + 20; END IF;
    RETURN LEAST(l_score, 100);
  END calc_risk_score;

  PROCEDURE submit_report(p_user_id IN NUMBER, p_reporter_type IN VARCHAR2,
                          p_channel IN VARCHAR2, p_district IN VARCHAR2,
                          p_injury IN CHAR, p_repeated IN CHAR, p_threats IN CHAR,
                          p_weapon IN CHAR, p_child IN CHAR,
                          p_case_code OUT VARCHAR2) IS
    l_score NUMBER;
  BEGIN
    start_action(p_user_id, 'SUBMIT_REPORT');
    IF p_reporter_type NOT IN ('SURVIVOR', 'THIRD_PARTY', 'ANONYMOUS') THEN
      RAISE_APPLICATION_ERROR(-20021, 'Reporter type must be SURVIVOR, THIRD_PARTY or ANONYMOUS.');
    END IF;
    IF p_channel NOT IN ('HOTLINE', 'SMS', 'IN_PERSON', 'WEB', 'THIRD_PARTY') THEN
      RAISE_APPLICATION_ERROR(-20021, 'Channel must be HOTLINE, SMS, IN_PERSON, WEB or THIRD_PARTY.');
    END IF;
    check_flag('Injury', p_injury);   check_flag('Repeated abuse', p_repeated);
    check_flag('Threats', p_threats); check_flag('Weapon', p_weapon);
    check_flag('Child involved', p_child);

    l_score := calc_risk_score(p_injury, p_repeated, p_threats, p_weapon, p_child);

    INSERT INTO reports (reporter_type, channel, entered_by, country_code, district, risk_score)
    VALUES (p_reporter_type, p_channel, p_user_id, 'RWA', p_district, l_score)
    RETURNING case_code INTO p_case_code;                
    COMMIT;

    DBMS_OUTPUT.PUT_LINE('OK: report received. Case code ' || p_case_code ||
                         ', risk score ' || l_score ||
                         CASE WHEN l_score >= 70 THEN ' (URGENT: alert created)' ELSE '' END || '.');
  END submit_report;

  PROCEDURE give_consent(p_user_id IN NUMBER, p_case_code IN VARCHAR2, p_share_with IN VARCHAR2) IS
    l_id NUMBER;
    l_n  NUMBER;
  BEGIN
    start_action(p_user_id, 'GIVE_CONSENT');
    l_id := get_report_id(p_case_code);
    IF p_share_with NOT IN ('HEALTH', 'POLICE', 'LEGAL', 'COUNSELLING', 'SHELTER') THEN
      RAISE_APPLICATION_ERROR(-20021, 'Share-with must be HEALTH, POLICE, LEGAL, COUNSELLING or SHELTER.');
    END IF;
    SELECT COUNT(*) INTO l_n FROM consents
    WHERE report_id = l_id AND share_with = p_share_with AND withdrawn_at IS NULL;
    IF l_n > 0 THEN
      RAISE_APPLICATION_ERROR(-20022, 'Consent to share with ' || p_share_with || ' is already active.');
    END IF;
    INSERT INTO consents (report_id, share_with, recorded_by) VALUES (l_id, p_share_with, p_user_id);
    COMMIT;
    DBMS_OUTPUT.PUT_LINE('OK: consent to share case ' || p_case_code || ' with ' || p_share_with || ' recorded.');
  END give_consent;

  PROCEDURE withdraw_consent(p_user_id IN NUMBER, p_case_code IN VARCHAR2, p_share_with IN VARCHAR2) IS
    l_id NUMBER;
  BEGIN
    start_action(p_user_id, 'WITHDRAW_CONSENT');
    l_id := get_report_id(p_case_code);
    UPDATE consents SET withdrawn_at = SYSTIMESTAMP
    WHERE  report_id = l_id AND share_with = p_share_with AND withdrawn_at IS NULL;
    IF SQL%ROWCOUNT = 0 THEN
      RAISE_APPLICATION_ERROR(-20022, 'There is no active consent to ' || p_share_with || ' to withdraw.');
    END IF;
    COMMIT;
    DBMS_OUTPUT.PUT_LINE('OK: consent to share with ' || p_share_with || ' withdrawn. Nothing new will be shared.');
  END withdraw_consent;

  PROCEDURE assess_case(p_user_id IN NUMBER, p_case_code IN VARCHAR2) IS
  BEGIN
    start_action(p_user_id, 'ASSESS_RISK');
    change_status(p_case_code, 'ASSESSED');
  END assess_case;

  PROCEDURE complete_safety_check(p_user_id IN NUMBER, p_case_code IN VARCHAR2) IS
    l_id NUMBER;
  BEGIN
    start_action(p_user_id, 'ASSESS_RISK');
    l_id := get_report_id(p_case_code);
    UPDATE reports SET safety_checked = 'Y' WHERE report_id = l_id;
    COMMIT;
    DBMS_OUTPUT.PUT_LINE('OK: safety checklist completed for case ' || p_case_code || '.');
  END complete_safety_check;

  PROCEDURE offer_support(p_user_id IN NUMBER, p_case_code IN VARCHAR2) IS
  BEGIN
    start_action(p_user_id, 'OFFER_SUPPORT');
    change_status(p_case_code, 'SUPPORTED');
  END offer_support;

  PROCEDURE record_medical_care(p_user_id IN NUMBER, p_case_code IN VARCHAR2, p_note IN VARCHAR2) IS
    l_id NUMBER;
  BEGIN
    start_action(p_user_id, 'RECORD_CARE');
    l_id := get_report_id(p_case_code);
    INSERT INTO case_tasks (report_id, task_type, assigned_to, due_at, status, completed_at)
    VALUES (l_id, 'MEDICAL_CARE', p_user_id, SYSTIMESTAMP, 'DONE', SYSTIMESTAMP);
    COMMIT;
    DBMS_OUTPUT.PUT_LINE('OK: medical care recorded for case ' || p_case_code || '.');
  END record_medical_care;

  PROCEDURE refer_case(p_user_id IN NUMBER, p_case_code IN VARCHAR2) IS
  BEGIN
    start_action(p_user_id, 'REFER_CASE');
    change_status(p_case_code, 'REFERRED');
  END refer_case;

  PROCEDURE open_investigation(p_user_id IN NUMBER, p_case_code IN VARCHAR2) IS
  BEGIN
    start_action(p_user_id, 'OPEN_INVESTIGATION');
    change_status(p_case_code, 'INVESTIGATING');
  END open_investigation;

  PROCEDURE close_case(p_user_id IN NUMBER, p_case_code IN VARCHAR2) IS
  BEGIN
    start_action(p_user_id, 'CLOSE_CASE');
    change_status(p_case_code, 'CLOSED');
  END close_case;

  
  PROCEDURE mark_overdue_tasks(p_user_id IN NUMBER) IS
    l_task_ids t_num_tab;
    l_rep_ids  t_num_tab;
  BEGIN
    start_action(p_user_id, 'RUN_MAINTENANCE');
    UPDATE case_tasks
    SET    status = 'OVERDUE'
    WHERE  status = 'OPEN' AND due_at < SYSTIMESTAMP
    RETURNING task_id, report_id BULK COLLECT INTO l_task_ids, l_rep_ids;

    IF l_task_ids.COUNT > 0 THEN
      FORALL i IN 1 .. l_task_ids.COUNT
        INSERT INTO alerts (report_id, task_id, alert_type, message)
        VALUES (l_rep_ids(i), l_task_ids(i), 'LATE_TASK',
                'Task ' || l_task_ids(i) || ' passed its deadline. A supervisor must act.');
    END IF;
    COMMIT;
    DBMS_OUTPUT.PUT_LINE('OK: ' || l_task_ids.COUNT || ' overdue task(s) found and alert(s) created.');
  END mark_overdue_tasks;

  PROCEDURE case_summary(p_user_id IN NUMBER, p_case_code IN VARCHAR2) IS
    l_id NUMBER;
    l_consents VARCHAR2(200);
    l_tasks    NUMBER;
    l_alerts   NUMBER;
  BEGIN
    start_action(p_user_id, 'VIEW_CASE');
    l_id := get_report_id(p_case_code);
    FOR r IN (SELECT * FROM reports WHERE report_id = l_id) LOOP
      SELECT NVL(LISTAGG(share_with, ', ') WITHIN GROUP (ORDER BY share_with), 'none')
      INTO   l_consents
      FROM   consents WHERE report_id = l_id AND withdrawn_at IS NULL;
      SELECT COUNT(*) INTO l_tasks  FROM case_tasks WHERE report_id = l_id AND status <> 'DONE';
      SELECT COUNT(*) INTO l_alerts FROM alerts     WHERE report_id = l_id AND resolved = 'N';
      DBMS_OUTPUT.PUT_LINE('-------- CASE ' || r.case_code || ' --------');
      DBMS_OUTPUT.PUT_LINE(RPAD('Status', 22)           || r.status);
      DBMS_OUTPUT.PUT_LINE(RPAD('Risk score', 22)       || r.risk_score || CASE WHEN r.is_urgent = 'Y' THEN '  (URGENT)' END);
      DBMS_OUTPUT.PUT_LINE(RPAD('Safety checklist', 22) || CASE r.safety_checked WHEN 'Y' THEN 'done' ELSE 'not done' END);
      DBMS_OUTPUT.PUT_LINE(RPAD('Active consent for', 22) || l_consents);
      DBMS_OUTPUT.PUT_LINE(RPAD('Open or late tasks', 22) || l_tasks);
      DBMS_OUTPUT.PUT_LINE(RPAD('Unresolved alerts', 22)  || l_alerts);
    END LOOP;
  END case_summary;

END safeher_case_pkg;
/
SHOW ERRORS

-- ---------- A FEW DEMO SERVICE PROVIDERS ----------
INSERT INTO service_providers (provider_name, provider_type, district, country_code)
VALUES ('Demo Health Centre', 'HEALTH', 'Gasabo', 'RWA');
INSERT INTO service_providers (provider_name, provider_type, district, country_code)
VALUES ('Demo Police Gender Desk', 'POLICE', 'Gasabo', 'RWA');
INSERT INTO service_providers (provider_name, provider_type, district, country_code)
VALUES ('Demo Safe House', 'SHELTER', 'Kicukiro', 'RWA');
INSERT INTO service_providers (provider_name, provider_type, district, country_code)
VALUES ('Demo Legal Aid Office', 'LEGAL', 'Nyarugenge', 'RWA');
INSERT INTO service_providers (provider_name, provider_type, district, country_code)
VALUES ('Demo Counselling Service', 'COUNSELLING', 'Gasabo', 'RWA');
COMMIT;