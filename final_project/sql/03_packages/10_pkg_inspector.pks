CREATE OR REPLACE PACKAGE pkg_inspector AS
    PROCEDURE approve_sale (p_user_id IN NUMBER, p_batch_id IN NUMBER, p_reason IN VARCHAR2 DEFAULT NULL);

    PROCEDURE quarantine_batch (p_user_id IN NUMBER, p_batch_id IN NUMBER, p_reason IN VARCHAR2);

    PROCEDURE release_batch (p_user_id IN NUMBER, p_batch_id IN NUMBER, p_reason IN VARCHAR2);

    PROCEDURE dispose_batch (p_user_id IN NUMBER, p_batch_id IN NUMBER, p_reason IN VARCHAR2);

    PROCEDURE close_alert (p_user_id IN NUMBER, p_alert_id IN NUMBER, p_note IN VARCHAR2);
END pkg_inspector;
/
