CREATE OR REPLACE TRIGGER trg_decision_status
AFTER INSERT ON batch_decisions
FOR EACH ROW
DECLARE
    v_new_status VARCHAR2(12);
    v_open       NUMBER;
BEGIN
    IF :NEW.decision_type = 'QUARANTINE' THEN
        v_new_status := 'QUARANTINED';
    ELSIF :NEW.decision_type = 'RELEASE' THEN
        SELECT COUNT(*) INTO v_open
        FROM   monitoring_sessions
        WHERE  batch_id = :NEW.batch_id AND status = 'OPEN';
        IF v_open > 0 THEN
            v_new_status := 'MONITORING';
        ELSE
            v_new_status := 'REGISTERED';
        END IF;
    ELSIF :NEW.decision_type = 'SELL' THEN
        v_new_status := 'SOLD';
    ELSIF :NEW.decision_type = 'DISPOSE' THEN
        v_new_status := 'DISPOSED';
    ELSE
        RETURN;
    END IF;

    UPDATE beef_batches SET status = v_new_status WHERE batch_id = :NEW.batch_id;

    IF :NEW.decision_type IN ('SELL', 'DISPOSE') THEN
        UPDATE monitoring_sessions
        SET    status = 'CLOSED', ended_at = SYSDATE
        WHERE  batch_id = :NEW.batch_id AND status = 'OPEN';

        UPDATE spoilage_alerts
        SET    status = 'CLOSED', closed_by = :NEW.decided_by, closed_at = SYSDATE,
               close_note = 'Closed automatically: batch ' || v_new_status
        WHERE  batch_id = :NEW.batch_id AND status <> 'CLOSED';
    END IF;
END;
/
