CREATE OR REPLACE PACKAGE pkg_technician AS
    PROCEDURE register_device (p_user_id   IN NUMBER,
                               p_serial_no IN VARCHAR2,
                               p_site_code IN VARCHAR2,
                               p_model     IN VARCHAR2 DEFAULT NULL);

    PROCEDURE calibrate_device (p_user_id IN NUMBER, p_device_id IN NUMBER);

    PROCEDURE set_device_status (p_user_id IN NUMBER, p_device_id IN NUMBER, p_status IN VARCHAR2);

    PROCEDURE submit_reading (p_user_id    IN NUMBER,
                              p_session_id IN NUMBER,
                              p_minute_no  IN NUMBER,
                              p_temp       IN NUMBER,
                              p_hum        IN NUMBER,
                              p_mq2        IN NUMBER,
                              p_mq3        IN NUMBER,
                              p_mq4        IN NUMBER,
                              p_mq5        IN NUMBER,
                              p_mq135      IN NUMBER,
                              p_mq136      IN NUMBER,
                              p_mq137      IN NUMBER,
                              p_mq138      IN NUMBER);
END pkg_technician;
/
