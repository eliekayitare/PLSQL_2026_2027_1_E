CREATE OR REPLACE TRIGGER trg_audit_decisions
AFTER INSERT ON batch_decisions
FOR EACH ROW
DECLARE
    v_action VARCHAR2(15);
BEGIN
    IF :NEW.decision_type = 'APPROVE_SALE' THEN
        v_action := 'APPROVE';
    ELSE
        v_action := :NEW.decision_type;
    END IF;

    pkg_security.write_audit(v_action, 'BATCH_DECISIONS', :NEW.batch_id, NULL,
                             :NEW.decision_type || ' by user ' || :NEW.decided_by, :NEW.reason);
END;
/
