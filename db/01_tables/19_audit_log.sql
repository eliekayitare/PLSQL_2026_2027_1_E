-- AUDIT_LOG: history of every important change and decision (who, what, when).
-- username is text, not a foreign key, so history survives if a user is removed.
CREATE TABLE audit_log (
  audit_id    NUMBER GENERATED ALWAYS AS IDENTITY
              CONSTRAINT pk_audit_log PRIMARY KEY,
  username    VARCHAR2(30)   NOT NULL,
  action      VARCHAR2(30)   NOT NULL,
  table_name  VARCHAR2(30),
  record_key  VARCHAR2(60),
  old_value   VARCHAR2(4000),
  new_value   VARCHAR2(4000),
  action_at   TIMESTAMP      DEFAULT SYSTIMESTAMP NOT NULL
);
CREATE INDEX ix_audit_log_time ON audit_log (action_at);
CREATE INDEX ix_audit_log_table ON audit_log (table_name, record_key);
COMMENT ON TABLE audit_log IS 'Who changed what and when';
