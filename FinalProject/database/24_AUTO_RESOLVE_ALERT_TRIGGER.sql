
/*
===============================================================================
PROJECT: NTAIMS
FILE: 24_AUTO_RESOLVE_ALERT_TRIGGER.sql

PURPOSE:
Automatically resolve an alert when its related incident is closed.

AUTOMATIC ACTION:
1. Detect an incident status change to CLOSED.
2. Find the alert linked to that incident.
3. Update the alert status to RESOLVED.

BUSINESS BENEFIT:
Keeps alert and incident statuses consistent after an investigation
has been completed.

RELATED BUSINESS RULE:
Business Rule 5 - Only authorized Security Analysts can close incidents.

===============================================================================
*/

CREATE OR REPLACE TRIGGER TRG_AUTO_RESOLVE_ALERT
AFTER UPDATE OF INCIDENT_STATUS ON INCIDENTS
FOR EACH ROW
WHEN (
    OLD.INCIDENT_STATUS <> 'CLOSED'
    AND NEW.INCIDENT_STATUS = 'CLOSED'
)
BEGIN
    /*
       STEP 1: Resolve the alert associated with the closed incident.

       The incident's ALERT_ID identifies the related alert.
       This update is performed automatically by the database.
    */
    UPDATE ALERTS
    SET ALERT_STATUS = 'RESOLVED'
    WHERE ALERT_ID = :NEW.ALERT_ID;

END;
/
