-- T4  trg_program_funds  (AFTER UPDATE OF status / DELETE on POLICY_SCENARIO, each row)
--                                                                      balance update + alert
-- A scenario becomes APPROVED  -> its budget is taken from the programme's remaining_funds.
--   Not enough left            -> refused with -20103 (R3 at programme level); approve()
--                                 rolls back, and the scenario stays SUBMITTED.
--   committed share reaches    -> an ALERT (BUDGET, WARNING) for the budget officer.
--   BUDGET_ALERT_SHARE (0.90)
-- An APPROVED scenario is purged -> its budget goes back to the programme.
--
-- The UPDATE ... WHERE remaining_funds >= budget checks and subtracts in ONE statement, so
-- two approvals at the same moment cannot both spend the last money (the second one waits
-- for the row lock, then finds too little left).
-- The change to GOVERNMENT_PROGRAM is written to the history by trg_audit_government_program.
--
-- Live rule change for the demo: UPDATE scenario_parameter SET param_value = 0.5
-- WHERE param_name = 'BUDGET_ALERT_SHARE' (the history trigger records who did it), approve.
-- A missing parameter raises -20020: approvals stop rather than run without the rule.

CREATE OR REPLACE TRIGGER trg_program_funds
  AFTER UPDATE OF status OR DELETE ON policy_scenario
  FOR EACH ROW
DECLARE
  l_alert_share NUMBER := pkg_assessment.param('BUDGET_ALERT_SHARE');  -- 0.90 = alert at 90 %
  l_code        government_program.code%TYPE;
  l_total       government_program.total_budget%TYPE;
  l_left        government_program.remaining_funds%TYPE;
BEGIN
  IF UPDATING AND :NEW.status = 'APPROVED' AND :OLD.status <> 'APPROVED' THEN
    UPDATE government_program
       SET remaining_funds = remaining_funds - :NEW.total_budget
     WHERE program_id = :NEW.program_id
       AND remaining_funds >= :NEW.total_budget
    RETURNING code, total_budget, remaining_funds INTO l_code, l_total, l_left;

    IF SQL%ROWCOUNT = 0 THEN
      SELECT code, remaining_funds INTO l_code, l_left
        FROM government_program WHERE program_id = :NEW.program_id;
      pkg_errors.raise_error(pkg_errors.c_budget_exceeded,
        'programme ' || l_code || ' has ' || TO_CHAR(l_left, 'FM999,999,999,999,990') ||
        ' RWF left; scenario needs ' || TO_CHAR(:NEW.total_budget, 'FM999,999,999,999,990'));
    END IF;

    IF l_total > 0 AND (l_total - l_left) / l_total >= l_alert_share THEN
      INSERT INTO alert (alert_type, severity, scenario_id, message)
      VALUES ('BUDGET', 'WARNING', :NEW.scenario_id,
              'Programme ' || l_code || ': ' || TO_CHAR(ROUND(100 * (l_total - l_left) / l_total, 1), 'FM990.0') ||
              ' % of ' || TO_CHAR(l_total, 'FM999,999,999,999,990') || ' RWF committed after scenario ' ||
              :NEW.name || ' v' || :NEW.version_no || '; ' || TO_CHAR(l_left, 'FM999,999,999,999,990') || ' RWF left');
    END IF;

  ELSIF DELETING AND :OLD.status = 'APPROVED' THEN                -- only an ADMIN purge gets here (T2)
    UPDATE government_program
       SET remaining_funds = remaining_funds + :OLD.total_budget
     WHERE program_id = :OLD.program_id;
  END IF;
END trg_program_funds;
/
SHOW ERRORS TRIGGER trg_program_funds
