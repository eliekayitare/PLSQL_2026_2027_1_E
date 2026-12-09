-- Name: ISIMBI KABERA Ghislaine | Student ID: 28036
-- Course: INSY 8311 Database Development with PL/SQL
-- Run as SOCIAL_28036 in XEPDB1.
-- Purpose: Install the four trigger actions. Run when imports are idle.

--Task1: Allow a batch to move from pending to approved, then to processed.
CREATE OR REPLACE TRIGGER trg_batch_status
BEFORE UPDATE OF batch_status ON import_batches
FOR EACH ROW
BEGIN
    IF :OLD.batch_status <> :NEW.batch_status
       AND NOT (
           (:OLD.batch_status = 'PENDING' AND :NEW.batch_status = 'APPROVED')
           OR
           (:OLD.batch_status = 'APPROVED' AND :NEW.batch_status = 'PROCESSED')
       ) THEN
        RAISE_APPLICATION_ERROR(
            -20020,
            'Invalid batch status change from '
            || :OLD.batch_status || ' to ' || :NEW.batch_status
        );
    END IF;
END;
/

SHOW ERRORS TRIGGER trg_batch_status
--Task 2: Create an alert when a new forecast predicts low engagement.
CREATE OR REPLACE TRIGGER trg_low_engagement_alert
AFTER INSERT ON engagement_forecasts
FOR EACH ROW
BEGIN
    IF :NEW.predicted_engagement < 5 THEN
        INSERT INTO forecast_alerts (forecast_id, alert_message)
        VALUES (:NEW.forecast_id, 'Predicted engagement is below 5 per tweet.');
    END IF;
END;
/

SHOW ERRORS TRIGGER trg_low_engagement_alert
--Task 3: Add a column for the approval date and time.
ALTER TABLE import_batches ADD (approved_at TIMESTAMP);

--Task 4: Record the time when a pending batch becomes approved.
CREATE OR REPLACE TRIGGER trg_batch_approval_time
BEFORE UPDATE OF batch_status ON import_batches
FOR EACH ROW
BEGIN
    IF :OLD.batch_status = 'PENDING'
       AND :NEW.batch_status = 'APPROVED' THEN
        :NEW.approved_at := SYSTIMESTAMP;
    END IF;
END;
/

SHOW ERRORS TRIGGER trg_batch_approval_time

-- Store the number of raw rows in each batch.
ALTER TABLE import_batches ADD (
    staged_row_count NUMBER DEFAULT 0 NOT NULL
);

-- Initialize the count for batches that already have staged rows.
UPDATE import_batches b
SET staged_row_count = (
    SELECT COUNT(*)
    FROM tweet_staging s
    WHERE s.batch_id = b.batch_id
);

COMMIT;

-- Keep batch counts up to date when raw rows are added, removed, or moved.
CREATE OR REPLACE TRIGGER trg_staged_row_count
AFTER INSERT OR DELETE OR UPDATE OF batch_id ON tweet_staging
FOR EACH ROW
BEGIN
    IF DELETING OR UPDATING THEN
        UPDATE import_batches
        SET staged_row_count = staged_row_count - 1
        WHERE batch_id = :OLD.batch_id;
    END IF;

    IF INSERTING OR UPDATING THEN
        UPDATE import_batches
        SET staged_row_count = staged_row_count + 1
        WHERE batch_id = :NEW.batch_id;
    END IF;
END;
/

SHOW ERRORS TRIGGER trg_staged_row_count