-- ============================================================================================
-- SafeHer | 07_triggers.sql
-- PURPOSE: It has 7 triggers: 
--   T1 trg_reports_before_insert   creates the case code automatically
--   T2 trg_reports_urgent_flag     fills is_urgent from the risk score (70 or more)
--   T3 trg_reports_status_rules    BLOCKS broken rules                                 
--   T4 trg_reports_urgent_alert    creates an ALERT and the first TASK
--   T5 trg_consents_withdrawn      creates an ALERT when consent is withdrawn
--   T6 trg_reports_audit           HISTORY: who changed a report, what, when
--   T7 trg_consents_audit          HISTORY: who changed a consent, what, when

-- AUTHOR: Munyemana Umuhoza Delice Christella | ID: 28208
-- =============================================================================================

CREATE SEQUENCE seq_case_code START WITH 1 INCREMENT BY 1 NOCACHE;

-- T1: automatic case code, for example SH-261211-00001
CREATE OR REPLACE TRIGGER trg_reports_before_insert
BEFORE INSERT ON reports
FOR EACH ROW
BEGIN
  IF :NEW.case_code IS NULL THEN
    :NEW.case_code := 'SH-' || TO_CHAR(SYSDATE, 'YYMMDD') || '-' ||
                      LPAD(seq_case_code.NEXTVAL, 5, '0');
  END IF;
END;
/

-- T2: a calculated value filled automatically
CREATE OR REPLACE TRIGGER trg_reports_urgent_flag
BEFORE INSERT OR UPDATE OF risk_score ON reports
FOR EACH ROW
BEGIN
  :NEW.is_urgent := CASE WHEN :NEW.risk_score >= 70 THEN 'Y' ELSE 'N' END;
END;
/

-- T3: blocks actions that break the rules (with clear error messages)
CREATE OR REPLACE TRIGGER trg_reports_status_rules
BEFORE UPDATE OF status ON reports
FOR EACH ROW
WHEN (NEW.status <> OLD.status)
DECLARE
  l_count NUMBER;

  FUNCTION step_no(p_status IN VARCHAR2) RETURN NUMBER IS
  BEGIN
    RETURN CASE p_status
             WHEN 'REPORTED'      THEN 1
             WHEN 'ASSESSED'      THEN 2
             WHEN 'SUPPORTED'     THEN 3
             WHEN 'REFERRED'      THEN 4
             WHEN 'INVESTIGATING' THEN 5
             WHEN 'CLOSED'        THEN 6
           END;
  END step_no;
BEGIN
  -- Rule 5: steps in order, no skipping, no going back
  IF step_no(:NEW.status) <> step_no(:OLD.status) + 1 THEN
    RAISE_APPLICATION_ERROR(-20010,
      'Steps cannot be skipped or reversed: ' || :OLD.status || ' to ' ||
      :NEW.status || ' is not allowed.');
  END IF;

  -- Rule 6: safety checklist before the investigation
  IF :NEW.status = 'INVESTIGATING' AND :NEW.safety_checked <> 'Y' THEN
    RAISE_APPLICATION_ERROR(-20011,
      'The safety checklist must be completed before the investigation starts.');
  END IF;

  -- Rule 3: consent before referral or investigation (urgent cases are the exception)
  IF :NEW.status = 'REFERRED' AND :NEW.is_urgent = 'N' THEN
    SELECT COUNT(*) INTO l_count
    FROM   consents
    WHERE  report_id = :NEW.report_id AND withdrawn_at IS NULL;
    IF l_count = 0 THEN
      RAISE_APPLICATION_ERROR(-20012,
        'Consent required: the survivor has not given active consent to share this case.');
    END IF;
  END IF;

  IF :NEW.status = 'INVESTIGATING' AND :NEW.is_urgent = 'N' THEN
    SELECT COUNT(*) INTO l_count
    FROM   consents
    WHERE  report_id = :NEW.report_id AND withdrawn_at IS NULL AND share_with = 'POLICE';
    IF l_count = 0 THEN
      RAISE_APPLICATION_ERROR(-20012,
        'Consent required: there is no active consent to share this case with the POLICE.');
    END IF;
  END IF;

  :NEW.updated_at := SYSTIMESTAMP;
END;
/

-- T4: urgent case -> alert + task due in 2 hours; normal case -> task due in 24 hours
CREATE OR REPLACE TRIGGER trg_reports_urgent_alert
AFTER INSERT OR UPDATE OF risk_score ON reports
FOR EACH ROW
BEGIN
  IF :NEW.risk_score >= 70 AND (INSERTING OR NVL(:OLD.risk_score, 0) < 70) THEN
    INSERT INTO alerts (report_id, alert_type, message)
    VALUES (:NEW.report_id, 'URGENT_CASE',
            'Urgent case ' || :NEW.case_code || ': risk score ' || :NEW.risk_score ||
            '. First contact is due within 2 hours.');
    INSERT INTO case_tasks (report_id, task_type, due_at)
    VALUES (:NEW.report_id, 'URGENT_FIRST_CONTACT', SYSTIMESTAMP + INTERVAL '2' HOUR);
  ELSIF INSERTING THEN
    INSERT INTO case_tasks (report_id, task_type, due_at)
    VALUES (:NEW.report_id, 'FIRST_CONTACT', SYSTIMESTAMP + INTERVAL '24' HOUR);
  END IF;
END;
/

-- T5: consent withdrawn -> alert (rule 4: nothing new may be shared)
CREATE OR REPLACE TRIGGER trg_consents_withdrawn
AFTER UPDATE OF withdrawn_at ON consents
FOR EACH ROW
WHEN (OLD.withdrawn_at IS NULL AND NEW.withdrawn_at IS NOT NULL)
BEGIN
  INSERT INTO alerts (report_id, alert_type, message)
  VALUES (:NEW.report_id, 'CONSENT_WITHDRAWN',
          'Consent to share with ' || :NEW.share_with ||
          ' was withdrawn. Do not share any new information.');
END;
/

-- T6: history of every change to a report
CREATE OR REPLACE TRIGGER trg_reports_audit
AFTER INSERT OR UPDATE OR DELETE ON reports
FOR EACH ROW
BEGIN
  IF INSERTING THEN
    INSERT INTO audit_log (user_id, action, table_name, record_id, new_value)
    VALUES (safeher_ctx_pkg.get_user, 'INSERT', 'REPORTS', :NEW.case_code,
            'status=' || :NEW.status || ', risk=' || :NEW.risk_score ||
            ', urgent=' || :NEW.is_urgent);
  ELSIF UPDATING THEN
    INSERT INTO audit_log (user_id, action, table_name, record_id, old_value, new_value)
    VALUES (safeher_ctx_pkg.get_user, 'UPDATE', 'REPORTS', :NEW.case_code,
            'status=' || :OLD.status || ', risk=' || :OLD.risk_score ||
            ', safety=' || :OLD.safety_checked,
            'status=' || :NEW.status || ', risk=' || :NEW.risk_score ||
            ', safety=' || :NEW.safety_checked);
  ELSE
    INSERT INTO audit_log (user_id, action, table_name, record_id, old_value)
    VALUES (safeher_ctx_pkg.get_user, 'DELETE', 'REPORTS', :OLD.case_code,
            'status=' || :OLD.status || ', risk=' || :OLD.risk_score);
  END IF;
END;
/

-- T7: history of every change to a consent
CREATE OR REPLACE TRIGGER trg_consents_audit
AFTER INSERT OR UPDATE ON consents
FOR EACH ROW
BEGIN
  IF INSERTING THEN
    INSERT INTO audit_log (user_id, action, table_name, record_id, new_value)
    VALUES (safeher_ctx_pkg.get_user, 'INSERT', 'CONSENTS', TO_CHAR(:NEW.report_id),
            'consent to share with ' || :NEW.share_with || ' granted');
  ELSE
    INSERT INTO audit_log (user_id, action, table_name, record_id, old_value, new_value)
    VALUES (safeher_ctx_pkg.get_user, 'UPDATE', 'CONSENTS', TO_CHAR(:NEW.report_id),
            'withdrawn_at=' || TO_CHAR(:OLD.withdrawn_at),
            'withdrawn_at=' || TO_CHAR(:NEW.withdrawn_at));
  END IF;
END;
/
SHOW ERRORS

-- Check: 7 triggers, all ENABLED
SELECT trigger_name, status FROM user_triggers ORDER BY trigger_name;