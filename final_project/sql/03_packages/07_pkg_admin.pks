CREATE OR REPLACE PACKAGE pkg_admin AS
    PROCEDURE create_user (p_user_id   IN NUMBER,
                           p_username  IN VARCHAR2,
                           p_full_name IN VARCHAR2,
                           p_email     IN VARCHAR2,
                           p_password  IN VARCHAR2,
                           p_role_code IN VARCHAR2,
                           p_site_code IN VARCHAR2 DEFAULT NULL);

    PROCEDURE set_user_status (p_user_id IN NUMBER, p_target_user_id IN NUMBER, p_status IN VARCHAR2);

    PROCEDURE change_role (p_user_id IN NUMBER, p_target_user_id IN NUMBER, p_role_code IN VARCHAR2);
END pkg_admin;
/
