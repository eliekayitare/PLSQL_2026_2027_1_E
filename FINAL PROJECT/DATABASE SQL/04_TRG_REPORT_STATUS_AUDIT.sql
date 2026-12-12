
CREATE OR REPLACE TRIGGER TRG_REPORT_STATUS_AUDIT
AFTER UPDATE OF REPORT_STATUS ON REPORTS
FOR EACH ROW
BEGIN
    IF :NEW.REPORT_STATUS <> :OLD.REPORT_STATUS THEN
        FB_SUPPORT_PKG.LOG_ACTION(
            p_user_id       => FB_SUPPORT_PKG.GET_CURRENT_USER(),
            p_action_type   => 'REPORT_STATUS_CHANGED',
            p_table_name    => 'REPORTS',
            p_record_id     => :NEW.REPORT_ID,
            p_old_status    => :OLD.REPORT_STATUS,
            p_new_status    => :NEW.REPORT_STATUS,
            p_action_details => 'Report status changed.'
        );
    END IF;
END;
/
