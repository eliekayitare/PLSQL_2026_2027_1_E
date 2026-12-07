/*
    Project: Global Commodity Price Prediction and Early Warning System
    Author: Manzi Kevin
    Purpose: Implement the audit logging procedure
*/

CREATE OR REPLACE PACKAGE BODY audit_pkg AS

    /*
       Procedure: log_change
       Purpose: Record user actions and affected database records
    */
    PROCEDURE log_change (
        p_user_id           IN audit_log.user_id%TYPE,
        p_actor_username    IN audit_log.actor_username%TYPE,
        p_action_type       IN audit_log.action_type%TYPE,
        p_object_name       IN audit_log.object_name%TYPE,
        p_record_key        IN audit_log.record_key%TYPE,
        p_old_values        IN CLOB DEFAULT NULL,
        p_new_values        IN CLOB DEFAULT NULL,
        p_event_description IN audit_log.event_description%TYPE DEFAULT NULL
    )
    IS
    BEGIN

        INSERT INTO audit_log (
            user_id,
            actor_username,
            action_type,
            object_name,
            record_key,
            old_values,
            new_values,
            event_description,
            action_at
        )
        VALUES (
            p_user_id,
            p_actor_username,
            p_action_type,
            p_object_name,
            p_record_key,
            p_old_values,
            p_new_values,
            p_event_description,
            SYSTIMESTAMP
        );

    END log_change;

END audit_pkg;
/