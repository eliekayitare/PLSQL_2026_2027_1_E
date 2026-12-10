
-- Increase batch status length to support
-- COMPLETED_WITH_ERRORS (21 characters).

ALTER TABLE IMPORT_BATCHES
MODIFY (BATCH_STATUS VARCHAR2(30));
