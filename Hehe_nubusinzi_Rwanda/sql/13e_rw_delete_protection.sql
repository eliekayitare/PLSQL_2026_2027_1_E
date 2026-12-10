-- Run as HEHE_RW_PROJECT using F5.
SET SERVEROUTPUT ON
WHENEVER SQLERROR EXIT SQL.SQLCODE

BEGIN
    IF USER <> 'HEHE_RW' THEN
        RAISE_APPLICATION_ERROR(-20001, 'Connect as HEHE_RW.');
    END IF;
END;
/

CREATE OR REPLACE TRIGGER trg_rw_no_alert_delete
BEFORE DELETE ON alerts
BEGIN
    RAISE_APPLICATION_ERROR(-20210, 'Alerts cannot be deleted.');
END;
/
SHOW ERRORS TRIGGER trg_rw_no_alert_delete

CREATE OR REPLACE TRIGGER trg_rw_no_warning_delete
BEFORE DELETE ON warnings
BEGIN
    RAISE_APPLICATION_ERROR(-20211, 'Warnings cannot be deleted.');
END;
/
SHOW ERRORS TRIGGER trg_rw_no_warning_delete

SELECT object_name, status
FROM user_objects
WHERE object_type = 'TRIGGER'
AND object_name IN ('TRG_RW_NO_ALERT_DELETE', 'TRG_RW_NO_WARNING_DELETE')
ORDER BY object_name;
