CREATE OR REPLACE TRIGGER trg_rw_classify_consumption
BEFORE INSERT OR UPDATE ON alcohol_responses
FOR EACH ROW
BEGIN
    IF :NEW.drinking_frequency = 96 THEN
        :NEW.consumption_status := 'NEVER';
    ELSIF :NEW.drinking_frequency = 0 THEN
        :NEW.consumption_status := 'FORMER';
    ELSIF :NEW.drinking_frequency BETWEEN 1 AND 31
       OR :NEW.drinking_frequency = 95 THEN
        :NEW.consumption_status := 'PAST_MONTH';
    ELSE
        RAISE_APPLICATION_ERROR(-20201, 'Invalid drinking frequency');
    END IF;
END;
/
SHOW ERRORS;
