CREATE OR REPLACE TRIGGER trg_block_unsafe_sale
BEFORE INSERT ON batch_decisions
FOR EACH ROW
DECLARE
    v_class_id   NUMBER;
    v_batch_code VARCHAR2(20);
BEGIN
    SELECT current_class_id, batch_code
    INTO   v_class_id, v_batch_code
    FROM   beef_batches
    WHERE  batch_id = :NEW.batch_id;

    IF :NEW.decision_type IN ('SELL', 'RELEASE') AND v_class_id = 4 THEN
        RAISE_APPLICATION_ERROR(-20020, 'Batch ' || v_batch_code ||
                                ' is SPOILED. It cannot be sold or released (rule R7).');
    END IF;
END;
/
