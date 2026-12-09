-- T5  trg_assessment_score  (BEFORE INSERT/UPDATE on VULNERABILITY_ASSESSMENT, each row)
--                                                                      calculated value (D16)
-- need_score is DERIVED from the household's flags: poverty, health gap, and the worse of
-- the water and sanitation gaps, with equal weight (the neutral score; scenarios use their
-- own weights):
--     need_score = (poor_flag + health_gap + GREATEST(water_gap, sanitation_gap)) / 3
--
-- The trigger is the one place that computes it, so it can never disagree with the flags:
--   * pkg_assessment inserts the flags only; this trigger fills the score;
--   * a flag corrected by hand gets a corrected score at once;
--   * need_score is in the UPDATE OF list too, so typing a score by hand is overwritten.
-- A BEFORE trigger can change :NEW before the row is written: no second UPDATE is needed.

CREATE OR REPLACE TRIGGER trg_assessment_score
  BEFORE INSERT OR UPDATE OF poor_flag, health_gap, water_gap, sanitation_gap, need_score
  ON vulnerability_assessment
  FOR EACH ROW
BEGIN
  :NEW.need_score := ROUND((:NEW.poor_flag + :NEW.health_gap
                            + GREATEST(:NEW.water_gap, :NEW.sanitation_gap)) / 3, 4);
END trg_assessment_score;
/
SHOW ERRORS TRIGGER trg_assessment_score
