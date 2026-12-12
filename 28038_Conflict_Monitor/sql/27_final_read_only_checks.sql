-- Run with F5 as CONFLICT_MONITOR in SQL Developer. This script only reads data.
SET PAGESIZE 200
SET LINESIZE 220
COLUMN object_name FORMAT A36
COLUMN table_name FORMAT A35
COLUMN trigger_name FORMAT A35
COLUMN oracle_username FORMAT A24
COLUMN role_name FORMAT A15
COLUMN grantee FORMAT A20
COLUMN privilege FORMAT A15

PROMPT === Live record counts ===
SELECT (SELECT COUNT(*) FROM ged_staging) AS staged,
       (SELECT COUNT(*) FROM incidents) AS incidents,
       (SELECT COUNT(*) FROM incident_load_rejections) AS initial_rejected
FROM dual;

PROMPT === Countries and incident counts ===
SELECT c.country_name, COUNT(i.event_id) AS incidents
FROM countries c LEFT JOIN incidents i ON i.country_id = c.country_id
GROUP BY c.country_name ORDER BY c.country_name;

PROMPT === Invalid schema objects (no rows is good) ===
SELECT object_name, object_type, status FROM user_objects
WHERE status <> 'VALID' ORDER BY object_type, object_name;

PROMPT === Four non-audit triggers ===
SELECT trigger_name, status FROM user_triggers
WHERE trigger_name IN ('INCIDENT_EVENT_YEAR_TRG', 'REGIONAL_REVIEW_IDENTITY_TRG',
 'REGIONAL_ALERT_RULE_TRG', 'STAGING_OFFICER_ACCESS_TRG') ORDER BY trigger_name;

PROMPT === Project accounts, roles and status ===
SELECT oracle_username, role_name, account_status FROM project_users ORDER BY oracle_username;

PROMPT === Direct grants on owner objects to AI account ===
SELECT table_name, privilege, grantable FROM user_tab_privs_made
WHERE grantee = 'CONFLICT_AI_READ' ORDER BY table_name, privilege;

PROMPT === Audit relationship status ===
SELECT constraint_name, table_name, status, validated FROM user_constraints
WHERE constraint_name IN ('THRESHOLD_AUDIT_COUNTRY_FK', 'REGIONAL_THRESHOLD_AUDIT_COUNTRY_FK')
ORDER BY constraint_name;
