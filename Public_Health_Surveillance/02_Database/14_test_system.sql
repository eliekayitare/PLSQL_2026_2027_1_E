
-- ==========================================
-- PUBLIC HEALTH DISEASE SURVEILLANCE SYSTEM
-- Student: Shema Cedric
-- Student ID: 29545
-- Course: INSY 8311
-- FILE: 14_test_system.sql
-- FINAL SYSTEM VALIDATION
-- Run after all database scripts are installed.
-- ==========================================

SET SERVEROUTPUT ON;

-- 1. Database object validation

PROMPT ==========================================
PROMPT DATABASE OBJECT VALIDATION
PROMPT ==========================================

SELECT object_type,
       COUNT(*) AS total_objects
FROM user_objects
GROUP BY object_type
ORDER BY object_type;

-- 2. Check invalid database objects

PROMPT INVALID DATABASE OBJECTS

SELECT object_name,
       object_type,
       status
FROM user_objects
WHERE status = 'INVALID';

-- 3. Validate database tables

PROMPT DATABASE TABLES

SELECT table_name
FROM user_tables
ORDER BY table_name;

SELECT COUNT(*) AS total_tables
FROM user_tables;

-- 4. Validate database constraints

PROMPT DATABASE CONSTRAINTS

SELECT constraint_type,
       status,
       COUNT(*) AS total_constraints
FROM user_constraints
GROUP BY constraint_type, status
ORDER BY constraint_type;

-- 5. Validate application roles

PROMPT APPLICATION USER ROLES

SELECT role_id,
       role_name
FROM user_roles
ORDER BY role_id;

-- 6. Validate user accounts

PROMPT APPLICATION USERS

SELECT u.user_id,
       u.username,
       r.role_name,
       u.status
FROM app_users u
JOIN user_roles r
    ON u.role_id = r.role_id
ORDER BY u.user_id;

-- 7. Validate database triggers

PROMPT DATABASE TRIGGERS

SELECT trigger_name,
       table_name,
       status
FROM user_triggers
ORDER BY trigger_name;

-- 8. Validate imported datasets

PROMPT IMPORT BATCHES

SELECT batch_id,
       file_name,
       total_records,
       successful_records,
       rejected_records,
       status
FROM import_batches
ORDER BY batch_id;

-- 9. Validate system record counts

PROMPT SYSTEM STATISTICS

SELECT 'Countries' AS category,
       COUNT(*) AS total
FROM countries

UNION ALL

SELECT 'Diseases', COUNT(*)
FROM diseases

UNION ALL

SELECT 'Health facilities', COUNT(*)
FROM health_facilities

UNION ALL

SELECT 'Surveillance records', COUNT(*)
FROM surveillance_records

UNION ALL

SELECT 'Outbreak alerts', COUNT(*)
FROM outbreak_alerts

UNION ALL

SELECT 'Disease forecasts', COUNT(*)
FROM disease_forecasts;

-- 10. Validate transformed surveillance records

PROMPT SURVEILLANCE DATA VALIDATION

SELECT batch_id,
       period_type,
       case_type,
       COUNT(*) AS total_records
FROM surveillance_records
GROUP BY batch_id, period_type, case_type
ORDER BY batch_id;

-- 11. Validate negative case counts

PROMPT NEGATIVE CASE COUNT VALIDATION

SELECT COUNT(*) AS invalid_records
FROM surveillance_records
WHERE cases < 0
   OR deaths < 0;

-- 12. Validate weekly report business rules

PROMPT WEEKLY REPORT VALIDATION

SELECT COUNT(*) AS invalid_reports
FROM weekly_reports
WHERE suspected_cases < 0
   OR confirmed_cases < 0
   OR recovered_cases < 0
   OR deaths < 0
   OR recovered_cases + deaths > confirmed_cases
   OR suspected_cases <> TRUNC(suspected_cases)
   OR confirmed_cases <> TRUNC(confirmed_cases)
   OR recovered_cases <> TRUNC(recovered_cases)
   OR deaths <> TRUNC(deaths);

-- 13. Validate rejected records

PROMPT REJECTED RECORDS

SELECT batch_id,
       rejection_reason,
       COUNT(*) AS total_rejected
FROM rejected_records
GROUP BY batch_id, rejection_reason
ORDER BY batch_id;

-- 14. Data quality report

PROMPT DATA QUALITY REPORT

SELECT *
FROM vw_data_quality_report;

-- 15. Validate outbreak alerts

PROMPT OUTBREAK ALERTS

SELECT alert_level,
       COUNT(*) AS total_alerts
FROM outbreak_alerts
GROUP BY alert_level
ORDER BY alert_level;

-- 16. Validate forecasting models

PROMPT FORECAST MODEL COUNTS

SELECT model_name,
       COUNT(*) AS total_forecasts
FROM disease_forecasts
GROUP BY model_name
ORDER BY model_name;

PROMPT FORECAST MODEL PERFORMANCE

SELECT *
FROM vw_model_performance;

PROMPT BEST FORECAST MODEL

SELECT *
FROM vw_best_forecast_model;

-- 17. Validate AI read-only views

PROMPT AI READ-ONLY VIEWS

SELECT view_name,
       read_only
FROM user_views
WHERE view_name LIKE 'VW_AI_%'
ORDER BY view_name;

-- 18. Validate audit records

PROMPT AUDIT LOG SUMMARY

SELECT table_name,
       action_type,
       COUNT(*) AS total_actions
FROM audit_logs
GROUP BY table_name, action_type
ORDER BY table_name;

-- 19. Validate administrator authorization

BEGIN
    pkg_user_session.set_user(11);
    pkg_security.require_role('ADMIN');

    DBMS_OUTPUT.PUT_LINE(
        'PASS: Administrator authorization accepted.'
    );

    pkg_user_session.clear_user;

EXCEPTION
    WHEN OTHERS THEN
        pkg_user_session.clear_user;
        DBMS_OUTPUT.PUT_LINE(
            'FAIL: ' || SQLERRM
        );
END;
/

-- 20. Validate unauthorized clerk access

BEGIN
    pkg_user_session.set_user(12);

    BEGIN
        pkg_security.require_role('ADMIN');

        DBMS_OUTPUT.PUT_LINE(
            'FAIL: Clerk received administrator access.'
        );

    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = -20103 THEN
                DBMS_OUTPUT.PUT_LINE(
                    'PASS: Unauthorized clerk access denied.'
                );
            ELSE
                DBMS_OUTPUT.PUT_LINE(
                    'FAIL: Unexpected error: ' || SQLERRM
                );
            END IF;
    END;

    pkg_user_session.clear_user;

EXCEPTION
    WHEN OTHERS THEN
        pkg_user_session.clear_user;
        DBMS_OUTPUT.PUT_LINE(
            'FAIL: ' || SQLERRM
        );
END;
/

-- 21. Final compilation status

PROMPT FINAL INVALID OBJECT COUNT

SELECT COUNT(*) AS invalid_objects
FROM user_objects
WHERE status = 'INVALID';

PROMPT ==========================================
PROMPT SYSTEM VALIDATION COMPLETED
PROMPT ==========================================
