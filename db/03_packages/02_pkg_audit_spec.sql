-- PKG_AUDIT (specification): writes AUDIT_LOG, "who did what and when".
-- Specifications are compiled before bodies: PKG_AUDIT's body uses PKG_SECURITY and
-- PKG_SECURITY's body uses PKG_AUDIT. A body only needs the other package's SPEC,
-- so: specs first (02, 03), then bodies (04, 05), and the circle compiles cleanly.

CREATE OR REPLACE PACKAGE pkg_audit AS
  -- The row is committed in its own (autonomous) transaction: it stays even when
  -- the action that was audited fails and is rolled back (a refused login, a denied action).
  PROCEDURE log_action (p_action    VARCHAR2,
                        p_table     VARCHAR2 DEFAULT NULL,
                        p_key       VARCHAR2 DEFAULT NULL,
                        p_old_value VARCHAR2 DEFAULT NULL,
                        p_new_value VARCHAR2 DEFAULT NULL);

  -- For the history triggers (phase 5). log_change writes in the SAME transaction as the
  -- change: if the change is rolled back, its history row disappears with it, so the
  -- history only ever shows changes that really happened. (log_action is the opposite:
  -- a refused action must stay in the log even though it is rolled back.)
  PROCEDURE log_change (p_action    VARCHAR2,
                        p_table     VARCHAR2,
                        p_key       VARCHAR2,
                        p_old_value VARCHAR2,
                        p_new_value VARCHAR2);

  -- TRUE when two values differ, counting NULL -> value and value -> NULL as a change
  -- (a plain a <> b is NULL, not TRUE, when one side is NULL). Numbers and dates are
  -- passed as text, which compares them correctly for this purpose.
  FUNCTION differs (p_before VARCHAR2, p_after VARCHAR2) RETURN BOOLEAN;

  -- Adds "column=value; " to the old and new texts, but only when the column changed.
  PROCEDURE add_diff (p_old    IN OUT NOCOPY VARCHAR2,
                      p_new    IN OUT NOCOPY VARCHAR2,
                      p_column VARCHAR2,
                      p_before VARCHAR2,
                      p_after  VARCHAR2);
END pkg_audit;
/
