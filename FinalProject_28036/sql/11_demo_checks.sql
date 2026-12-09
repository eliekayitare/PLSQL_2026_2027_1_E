-- Name: ISIMBI KABERA Ghislaine | Student ID: 28036
-- Purpose: Demonstrate the import results, analyst reports, and manager access.
-- Run each task separately in the worksheet named in its comment.

-- Task 1: Social Media Final Project (SOCIAL_28036).
-- Show the import totals and explain why rows were rejected.
SET SERVEROUTPUT ON

BEGIN
    admin_pkg.show_import(1);
    admin_pkg.show_rejections(1);
END;
/

-- Task 2: Social Media Analyst (SOCIAL_ANALYST_28036).
-- Show the analysis results and the forecast already saved in Oracle.
SET SERVEROUTPUT ON

BEGIN
    social_28036.report_pkg.show_top_tweets;
    social_28036.report_pkg.show_top_hashtags;
    social_28036.report_pkg.show_engagement_by_time;
    social_28036.report_pkg.show_engagement_by_language;
    social_28036.report_pkg.show_daily_engagement;
    social_28036.report_pkg.show_forecasts;
END;
/

-- Task 3: Social Media Manager (SOCIAL_MANAGER_28036).
-- Confirm that the manager can view the forecast and its alert.
SET SERVEROUTPUT ON

BEGIN
    social_28036.report_pkg.show_forecasts;
END;
/

-- Task 4: Social Media Manager (SOCIAL_MANAGER_28036).
-- Try an analyst-only action. The expected result is ORA-20011.
-- The rollback also protects the demo if the permission check fails.
BEGIN
    SAVEPOINT before_manager_test;
    social_28036.report_pkg.generate_forecast;
    ROLLBACK TO before_manager_test;
    RAISE_APPLICATION_ERROR(-20050, 'Test failed: manager generated a forecast.');
EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK TO before_manager_test;
        RAISE;
END;
/