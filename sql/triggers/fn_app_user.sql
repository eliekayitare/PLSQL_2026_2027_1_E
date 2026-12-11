
-- who is acting (website user, else database user).
-- Used by every audit trigger. Run this file FIRST.
-- Who is acting: the website user (CLIENT_IDENTIFIER, set by
-- the website after login), else the database user.
CREATE OR REPLACE FUNCTION fn_app_user RETURN VARCHAR2 IS
BEGIN
    RETURN SUBSTR(NVL(SYS_CONTEXT('USERENV', 'CLIENT_IDENTIFIER'), USER), 1, 50);
END fn_app_user;
/

-- Check
SELECT object_name, object_type, status FROM user_objects
WHERE  object_name = 'FN_APP_USER';
