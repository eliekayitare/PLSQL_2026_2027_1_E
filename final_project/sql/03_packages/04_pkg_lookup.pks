CREATE OR REPLACE PACKAGE pkg_lookup AS
    FUNCTION batch_id_of (p_batch_code IN VARCHAR2) RETURN NUMBER;

    FUNCTION device_id_of (p_serial_no IN VARCHAR2) RETURN NUMBER;

    FUNCTION open_session_of (p_batch_code IN VARCHAR2) RETURN NUMBER;

    FUNCTION next_minute (p_batch_code IN VARCHAR2) RETURN NUMBER;
END pkg_lookup;
/
