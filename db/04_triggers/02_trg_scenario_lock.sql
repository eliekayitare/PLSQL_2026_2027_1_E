-- T2  trg_scenario_lock  (BEFORE INSERT/UPDATE/DELETE on POLICY_SCENARIO, each row)    rule R6
--
-- The scenario workflow, enforced on the table itself:
--
--   INSERT    : a new scenario starts as DRAFT                               else -20024
--   DRAFT     : may change, may become SUBMITTED; nothing else               else -20024
--               its budget may not drop below what is already allocated     else -20103
--   SUBMITTED : only the status may change, to APPROVED or REJECTED          else -20106
--   APPROVED,
--   REJECTED  : nothing may change; DELETE refused (only a DRAFT)           else -20106
--
-- Every status change also needs a logged-in, ACTIVE analyst (R5), and an approval must
-- carry that analyst as approver. So a typed
--     UPDATE policy_scenario SET status = 'APPROVED' ...
-- in SQL Developer is refused exactly like a wrong call to the package.
-- pkg_scenario.purge_scenario (ADMIN) is the one way past, through its private flag.
--
-- Reading pkg_security / pkg_scenario is safe here: this trigger never reads POLICY_SCENARIO,
-- so there is no mutating-table problem (require_role reads SYSTEM_USER, another table).

CREATE OR REPLACE TRIGGER trg_scenario_lock
  BEFORE INSERT OR UPDATE OR DELETE ON policy_scenario
  FOR EACH ROW
DECLARE
  l_content_changed BOOLEAN;
  l_allocated       NUMBER;
BEGIN
  IF pkg_scenario.is_purging THEN
    RETURN;
  END IF;

  IF INSERTING THEN
    IF :NEW.status <> 'DRAFT' THEN
      pkg_errors.raise_error(pkg_errors.c_wrong_status, 'a new scenario must start as DRAFT');
    END IF;
    RETURN;
  END IF;

  IF DELETING THEN
    IF :OLD.status <> 'DRAFT' THEN
      pkg_errors.raise_error(pkg_errors.c_scenario_locked,
        'scenario ' || :OLD.scenario_id || ' is ' || :OLD.status || ': only an ADMIN purge can delete it');
    END IF;
    RETURN;
  END IF;

  -- UPDATING: did anything other than the status / approver / approval time change?
  l_content_changed :=
       pkg_audit.differs(:OLD.name,            :NEW.name)
    OR pkg_audit.differs(:OLD.version_no,      :NEW.version_no)
    OR pkg_audit.differs(:OLD.parent_id,       :NEW.parent_id)
    OR pkg_audit.differs(:OLD.program_id,      :NEW.program_id)
    OR pkg_audit.differs(:OLD.total_budget,    :NEW.total_budget)
    OR pkg_audit.differs(:OLD.share_health,    :NEW.share_health)
    OR pkg_audit.differs(:OLD.share_education, :NEW.share_education)
    OR pkg_audit.differs(:OLD.share_water,     :NEW.share_water)
    OR pkg_audit.differs(:OLD.weight_poor,     :NEW.weight_poor)
    OR pkg_audit.differs(:OLD.weight_health,   :NEW.weight_health)
    OR pkg_audit.differs(:OLD.weight_water,    :NEW.weight_water)
    OR pkg_audit.differs(:OLD.created_by,      :NEW.created_by);

  IF :OLD.status IN ('APPROVED', 'REJECTED') THEN
    pkg_errors.raise_error(pkg_errors.c_scenario_locked,
      'scenario ' || :OLD.scenario_id || ' is ' || :OLD.status);

  ELSIF :OLD.status = 'SUBMITTED' THEN
    IF l_content_changed OR :NEW.status NOT IN ('APPROVED', 'REJECTED') THEN
      pkg_errors.raise_error(pkg_errors.c_scenario_locked,
        'scenario ' || :OLD.scenario_id || ' is SUBMITTED: it can only be approved or rejected');
    END IF;

  ELSE                                                            -- DRAFT
    IF :NEW.status NOT IN ('DRAFT', 'SUBMITTED') THEN
      pkg_errors.raise_error(pkg_errors.c_wrong_status,
        'scenario ' || :OLD.scenario_id || ' is a DRAFT: submit it first');
    END IF;
    IF :NEW.total_budget < :OLD.total_budget THEN                 -- R3 from the other side
      SELECT NVL(SUM(amount_rwf), 0) INTO l_allocated
        FROM scenario_allocation WHERE scenario_id = :OLD.scenario_id;
      IF l_allocated > :NEW.total_budget THEN
        pkg_errors.raise_error(pkg_errors.c_budget_exceeded,
          'scenario ' || :OLD.scenario_id || ' already allocates ' || l_allocated || ' RWF');
      END IF;
    END IF;
  END IF;

  IF :NEW.status <> :OLD.status THEN
    pkg_security.require_role('ANALYST');                         -- R5, also for typed SQL
    IF :NEW.status = 'APPROVED'
       AND (:NEW.approved_by IS NULL OR :NEW.approved_by <> pkg_security.current_user_id) THEN
      pkg_errors.raise_error(pkg_errors.c_not_authorised,
        'the approver must be the analyst who is logged in');
    END IF;
  END IF;
END trg_scenario_lock;
/
SHOW ERRORS TRIGGER trg_scenario_lock
