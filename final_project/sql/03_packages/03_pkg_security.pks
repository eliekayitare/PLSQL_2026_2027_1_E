CREATE OR REPLACE PACKAGE pkg_security AS
    g_user_id  NUMBER;

    PROCEDURE check_access (p_user_id IN NUMBER, p_action IN VARCHAR2);

    FUNCTION has_permission (p_role_id IN NUMBER, p_action IN VARCHAR2) RETURN VARCHAR2;

    PROCEDURE check_site_scope (p_user_id IN NUMBER, p_batch_id IN NUMBER);

    PROCEDURE check_batch_open (p_batch_id IN NUMBER);

    PROCEDURE login (p_username  IN  VARCHAR2,
                     p_password  IN  VARCHAR2,
                     o_user_id   OUT NUMBER,
                     o_role_code OUT VARCHAR2);

    PROCEDURE write_audit (p_action    IN VARCHAR2,
                           p_table     IN VARCHAR2,
                           p_record_id IN VARCHAR2,
                           p_old_value IN VARCHAR2,
                           p_new_value IN VARCHAR2,
                           p_note      IN VARCHAR2 DEFAULT NULL);
END pkg_security;
/
