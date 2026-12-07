/*
    Project: Global Commodity Price Prediction and Early Warning System
    Author: Manzi Kevin
    Purpose: Define the audit logging package
*/

CREATE OR REPLACE PACKAGE audit_pkg AS

    PROCEDURE log_change (
        p_user_id          IN audit_log.user_id%TYPE,
        p_actor_username   IN audit_log.actor_username%TYPE,
        p_action_type      IN audit_log.action_type%TYPE,
        p_object_name      IN audit_log.object_name%TYPE,
        p_record_key       IN audit_log.record_key%TYPE,
        p_old_values       IN CLOB DEFAULT NULL,
        p_new_values       IN CLOB DEFAULT NULL,
        p_event_description IN audit_log.event_description%TYPE DEFAULT NULL
    );

END audit_pkg;
/