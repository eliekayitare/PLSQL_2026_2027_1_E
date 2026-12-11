-- =====================================================================
-- 20_pkg_web.sql        run as AIR_QUALITY, after 18_pkg_app.sql
-- Two small functions for the website (Streamlit): who is logging in, and what is his role.
-- The website has NO rules of its own: it only calls PL/SQL, and PL/SQL decides.
-- NOTE: this login only checks the username (a demo). A real system would also check a password.
-- =====================================================================
CREATE OR REPLACE PACKAGE pkg_web AS
  FUNCTION login   (p_username IN VARCHAR2) RETURN NUMBER;     -- returns the user number
  FUNCTION role_of (p_user_id  IN NUMBER)   RETURN VARCHAR2;   -- returns the role name
END pkg_web;
/

CREATE OR REPLACE PACKAGE BODY pkg_web AS

  FUNCTION login (p_username IN VARCHAR2) RETURN NUMBER IS
    v_id      app_users.user_id%TYPE;
    v_status  app_users.status%TYPE;
  BEGIN
    SELECT user_id, status
      INTO v_id, v_status
      FROM app_users
     WHERE username = LOWER(TRIM(p_username));

    IF v_status <> 'ACTIVE' THEN
      RAISE_APPLICATION_ERROR(-20001, 'Your account is inactive. Contact the admin.');
    END IF;
    RETURN v_id;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RAISE_APPLICATION_ERROR(-20003, 'Unknown user. Access denied.');
  END login;


  FUNCTION role_of (p_user_id IN NUMBER) RETURN VARCHAR2 IS
    v_role  roles.role_name%TYPE;
  BEGIN
    SELECT r.role_name
      INTO v_role
      FROM app_users u
      JOIN roles r ON r.role_id = u.role_id
     WHERE u.user_id = p_user_id;
    RETURN v_role;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RAISE_APPLICATION_ERROR(-20003, 'Unknown user. Access denied.');
  END role_of;

END pkg_web;
/

SHOW ERRORS
