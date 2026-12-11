SET DEFINE OFF;

CREATE USER KIVUGUARD_APP
IDENTIFIED BY "kivuguard123";

GRANT CREATE SESSION TO KIVUGUARD_APP;

GRANT EXECUTE ON KIVUGUARD.PKG_SECURITY
TO KIVUGUARD_APP;

SELECT * FROM KIVUGUARD.USERS;

SET SERVEROUTPUT ON;
SET DEFINE OFF;

BEGIN
    KIVUGUARD.pkg_security.login(
        'username',
        'password'
    );

    DBMS_OUTPUT.PUT_LINE(
        'Role: ' || KIVUGUARD.pkg_security.get_current_role()
    );
END;
/

BEGIN
    KIVUGUARD.pkg_security.require_role('ADMIN');
END;
/

UPDATE KIVUGUARD.users
SET status = 'INACTIVE'
WHERE username = 'fisherman01';

ROLLBACK;
