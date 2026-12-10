-- PKG_SECURITY (specification): who is the UHIS user of this session, and may they do this?
-- Every UHIS procedure starts with   pkg_security.require_role('ANALYST');   (rule R5)

CREATE OR REPLACE PACKAGE pkg_security AS
  -- Only once, when SYSTEM_USER has no ADMIN yet (install time).
  PROCEDURE create_first_admin (p_username VARCHAR2, p_password VARCHAR2, p_full_name VARCHAR2);

  PROCEDURE login  (p_username VARCHAR2, p_password VARCHAR2);
  PROCEDURE logout;

  -- For the automatic data load only: the compiler refuses any caller except PKG_PIPELINE
  -- (ACCESSIBLE BY). Starts a session as the service account uhis_scheduler without a
  -- password, because a job has nobody to type one. Its real password is random and was
  -- never shown, so no person can log in as it. INACTIVE account = automation switched off.
  PROCEDURE start_system_session ACCESSIBLE BY (PACKAGE pkg_pipeline);

  FUNCTION current_username    RETURN VARCHAR2;   -- NULL when nobody is logged in
  FUNCTION current_user_id     RETURN NUMBER;
  FUNCTION current_role        RETURN VARCHAR2;
  FUNCTION current_district_id RETURN NUMBER;

  -- Stops with -20011 (not logged in), -20013 (inactive) or -20012 (role not in the list).
  -- p_roles: one role or a comma list, e.g. 'ANALYST' or 'ANALYST,BUDGET_OFFICER'
  PROCEDURE require_role (p_roles VARCHAR2);
  -- A DISTRICT_OFFICER may only see their own district (-20014); other roles pass.
  PROCEDURE require_district (p_district_id NUMBER);

  -- ADMIN only
  PROCEDURE create_user (p_username VARCHAR2, p_password VARCHAR2, p_full_name VARCHAR2,
                         p_role VARCHAR2, p_district_code NUMBER DEFAULT NULL);
  PROCEDURE set_status  (p_username VARCHAR2, p_status VARCHAR2);
  -- ADMIN sets a new password for another user who has forgotten theirs
  PROCEDURE reset_password (p_username VARCHAR2, p_new_password VARCHAR2);
  -- ADMIN only: removes an account that has no records (a test account, a typing mistake).
  -- An account that created or approved anything is kept for the history: deactivate it.
  PROCEDURE delete_user (p_username VARCHAR2);

  -- any logged-in user, for their own account
  PROCEDURE change_password (p_old_password VARCHAR2, p_new_password VARCHAR2);
END pkg_security;
/
