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
END pkg_audit;
/
