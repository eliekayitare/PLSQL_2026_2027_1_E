CREATE OR REPLACE TRIGGER TRG_REPORT_STATUS_VALIDATION
BEFORE UPDATE OF REPORT_STATUS ON REPORTS
FOR EACH ROW
DECLARE
    v_count NUMBER;
BEGIN
    IF :NEW.REPORT_STATUS = :OLD.REPORT_STATUS THEN
        RETURN;
    END IF;

    IF :NEW.REPORT_STATUS = 'RETURNED' THEN

        SELECT COUNT(*)
        INTO v_count
        FROM CLAIMS C
        JOIN HANDOVERS H ON H.CLAIM_ID = C.CLAIM_ID
        JOIN MATCHES M
          ON M.FOUND_REPORT_ID = C.FOUND_REPORT_ID
        WHERE C.CLAIM_STATUS = 'APPROVED'
          AND M.MATCH_STATUS = 'CONFIRMED'
          AND (
              M.FOUND_REPORT_ID = :OLD.REPORT_ID
              OR M.LOST_REPORT_ID = :OLD.REPORT_ID
          );

        IF v_count = 0 THEN
            RAISE_APPLICATION_ERROR(
                -20021,
                'Return rejected: approved claim, confirmed match and handover required.'
            );
        END IF;

        RETURN;
    END IF;

    IF NOT (
        (:OLD.REPORT_STATUS = 'OPEN'
         AND :NEW.REPORT_STATUS IN ('MATCHED', 'CLAIM_PENDING'))
        OR
        (:OLD.REPORT_STATUS = 'MATCHED'
         AND :NEW.REPORT_STATUS IN ('OPEN', 'CLAIM_PENDING'))
        OR
        (:OLD.REPORT_STATUS = 'CLAIM_PENDING'
         AND :NEW.REPORT_STATUS IN ('OPEN', 'MATCHED'))
    ) THEN
        RAISE_APPLICATION_ERROR(
            -20020,
            'Invalid report status transition.'
        );
    END IF;
END;
/