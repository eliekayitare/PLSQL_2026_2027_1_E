CREATE OR REPLACE TRIGGER trg_audit_users
AFTER INSERT OR UPDATE OF status, role_id ON app_users
FOR EACH ROW
BEGIN
    IF INSERTING THEN
        pkg_security.write_audit('INSERT', 'APP_USERS', :NEW.user_id, NULL,
                                 :NEW.username || ' (role ' || :NEW.role_id || ', ' || :NEW.status || ')');
        RETURN;
    END IF;

    IF :NEW.status <> :OLD.status THEN
        pkg_security.write_audit('UPDATE', 'APP_USERS', :NEW.user_id, 'status ' || :OLD.status,
                                 'status ' || :NEW.status, 'User ' || :NEW.username);
    END IF;

    IF :NEW.role_id <> :OLD.role_id THEN
        pkg_security.write_audit('UPDATE', 'APP_USERS', :NEW.user_id, 'role ' || :OLD.role_id,
                                 'role ' || :NEW.role_id, 'User ' || :NEW.username);
    END IF;
END;
/
