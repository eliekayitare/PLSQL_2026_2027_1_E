-- T3  trg_household_review  (AFTER UPDATE on HOUSEHOLD, each row)            status update
--
-- A household's assessment is computed from its consumption, poverty status, size, water
-- and toilet. When one of those values is corrected after the assessment, the assessment
-- is out of date: the trigger marks it needs_review = 'Y' so the analyst sees it.
-- (Running pkg_assessment.assess_households again recomputes everything.)
--
-- "UPDATE OF col, ..." fires only when one of these columns is in the SET list; the
-- differs() test then skips updates that write the same value again.
-- The history row is written in the same transaction (log_change): roll the correction
-- back and the flag and its history disappear together.

CREATE OR REPLACE TRIGGER trg_household_review
  AFTER UPDATE OF consumption, consumption_ae, real_cons_ae, poverty_status, hh_size,
                  adult_equiv, water_source, water_minutes, toilet_type, is_outlier
  ON household
  FOR EACH ROW
BEGIN
  IF    pkg_audit.differs(:OLD.consumption,    :NEW.consumption)
     OR pkg_audit.differs(:OLD.consumption_ae, :NEW.consumption_ae)
     OR pkg_audit.differs(:OLD.real_cons_ae,   :NEW.real_cons_ae)
     OR pkg_audit.differs(:OLD.poverty_status, :NEW.poverty_status)
     OR pkg_audit.differs(:OLD.hh_size,        :NEW.hh_size)
     OR pkg_audit.differs(:OLD.adult_equiv,    :NEW.adult_equiv)
     OR pkg_audit.differs(:OLD.water_source,   :NEW.water_source)
     OR pkg_audit.differs(:OLD.water_minutes,  :NEW.water_minutes)
     OR pkg_audit.differs(:OLD.toilet_type,    :NEW.toilet_type)
     OR pkg_audit.differs(:OLD.is_outlier,     :NEW.is_outlier) THEN

    UPDATE vulnerability_assessment
       SET needs_review = 'Y'
     WHERE household_id = :NEW.household_id
       AND needs_review = 'N';

    IF SQL%ROWCOUNT > 0 THEN
      pkg_audit.log_change('REVIEW_FLAG', 'VULNERABILITY_ASSESSMENT', 'household ' || :NEW.household_id,
                           'needs_review=N', 'needs_review=Y (household data changed)');
    END IF;
  END IF;
END trg_household_review;
/
SHOW ERRORS TRIGGER trg_household_review
