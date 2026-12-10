
-- ============================================================
-- NTAIMS - PROTECT IMPORTED TRAFFIC RECORDS
-- Business Rule 2:
-- Successfully imported traffic records must remain unchanged.
-- ============================================================

CREATE OR REPLACE TRIGGER TRG_PROTECT_TRAFFIC_RECORDS
BEFORE UPDATE OR DELETE
ON TRAFFIC_RECORDS
FOR EACH ROW
BEGIN
    IF UPDATING THEN
        RAISE_APPLICATION_ERROR(
            -20020,
            'Modification rejected: imported traffic records are immutable.'
        );
    ELSIF DELETING THEN
        RAISE_APPLICATION_ERROR(
            -20021,
            'Deletion rejected: imported traffic records must be preserved.'
        );
    END IF;
END;
/

-- Verify trigger creation
SELECT TRIGGER_NAME,
       TABLE_NAME,
       TRIGGERING_EVENT,
       STATUS
FROM USER_TRIGGERS
WHERE TRIGGER_NAME = 'TRG_PROTECT_TRAFFIC_RECORDS';
