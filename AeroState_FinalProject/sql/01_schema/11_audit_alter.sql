-- =====================================================================
-- AeroState: 11_audit_alter.sql   (run as AEROSTATE)
-- Changes AUDIT_LOG so it can record decisions (CLOSE_ALERT, LOAD, ...)
-- and keeps BOTH the application user and the database user.
-- Run ONCE.
-- =====================================================================
ALTER TABLE audit_log DROP CONSTRAINT ck_audit_a;

ALTER TABLE audit_log ADD CONSTRAINT ck_audit_a CHECK (action IN
  ('INSERT','UPDATE','DELETE','LOAD','SET_THRESHOLD','OPEN_ALERT',
   'CLOSE_ALERT','NOTIFY','CREATE_USER','SET_STATUS'));

ALTER TABLE audit_log ADD (
  db_user VARCHAR2(30) DEFAULT SYS_CONTEXT('USERENV','SESSION_USER') NOT NULL
);

-- Check
SELECT column_name, data_type FROM user_tab_columns
WHERE  table_name = 'AUDIT_LOG' ORDER BY column_id;
