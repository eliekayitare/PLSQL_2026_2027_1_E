
CREATE OR REPLACE TRIGGER TRG_HANDOVER_AUDIT
AFTER INSERT ON HANDOVERS
FOR EACH ROW
BEGIN
    FB_SUPPORT_PKG.LOG_ACTION(
        p_user_id       => :NEW.HANDED_OVER_BY,
        p_action_type   => 'HANDOVER_RECORDED',
        p_table_name    => 'HANDOVERS',
        p_record_id     => :NEW.HANDOVER_ID,
        p_old_status    => NULL,
        p_new_status    => 'RECORDED',
        p_action_details =>
            'Claim ID: ' || :NEW.CLAIM_ID ||
            '; Received by user ID: ' || :NEW.RECEIVED_BY
    );
END;
/
