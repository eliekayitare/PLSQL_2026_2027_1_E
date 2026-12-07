
/*
    Project: Global Commodity Price Prediction and Early Warning System
    Author: Manzi Kevin
    Purpose: Automatically manage price alert review timestamps
*/

CREATE OR REPLACE TRIGGER trg_price_alert_review_timestamp
BEFORE INSERT OR UPDATE ON price_alerts
FOR EACH ROW
BEGIN
    IF INSERTING THEN

        IF :NEW.status = 'OPEN' THEN
            :NEW.reviewed_at := NULL;
        ELSE
            :NEW.reviewed_at :=
                GREATEST(
                    NVL(:NEW.reviewed_at, CAST(SYSTIMESTAMP AS TIMESTAMP)),
                    :NEW.created_at
                );
        END IF;

    ELSE

        IF :NEW.status = 'OPEN' THEN
            :NEW.reviewed_at := NULL;

        ELSIF :OLD.status = 'OPEN' THEN
            :NEW.reviewed_at :=
                GREATEST(
                    CAST(SYSTIMESTAMP AS TIMESTAMP),
                    :NEW.created_at
                );

        ELSE
            :NEW.reviewed_at :=
                GREATEST(
                    NVL(
                        :OLD.reviewed_at,
                        NVL(:NEW.reviewed_at, CAST(SYSTIMESTAMP AS TIMESTAMP))
                    ),
                    :NEW.created_at
                );
        END IF;

    END IF;
END;
/
