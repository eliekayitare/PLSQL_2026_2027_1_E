CREATE OR REPLACE TRIGGER TRG_MATCH_AUDIT
AFTER UPDATE OF MATCH_STATUS ON MATCHES
FOR EACH ROW
BEGIN
    IF :OLD.MATCH_STATUS <> :NEW.MATCH_STATUS THEN

        FB_SUPPORT_PKG.LOG_ACTION(
            p_user_id       => :NEW.REVIEWED_BY,
            p_action_type   => 'MATCH_STATUS_CHANGED',
            p_table_name    => 'MATCHES',
            p_record_id     => :NEW.MATCH_ID,
            p_old_status    => :OLD.MATCH_STATUS,
            p_new_status    => :NEW.MATCH_STATUS,
            p_action_details => 'Match decision reviewed.'
        );

    END IF;
END;
/