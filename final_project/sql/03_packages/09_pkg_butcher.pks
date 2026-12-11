CREATE OR REPLACE PACKAGE pkg_butcher AS
    PROCEDURE register_batch (p_user_id    IN NUMBER,
                              p_batch_code IN VARCHAR2,
                              p_cut_type   IN VARCHAR2,
                              p_weight_kg  IN NUMBER,
                              p_supplier   IN VARCHAR2 DEFAULT NULL);

    PROCEDURE start_monitoring (p_user_id IN NUMBER, p_batch_id IN NUMBER, p_device_id IN NUMBER);

    PROCEDURE end_monitoring (p_user_id IN NUMBER, p_batch_id IN NUMBER);

    PROCEDURE record_sale (p_user_id IN NUMBER, p_batch_id IN NUMBER, p_weight_kg IN NUMBER);

    PROCEDURE acknowledge_alert (p_user_id IN NUMBER, p_alert_id IN NUMBER);
END pkg_butcher;
/
