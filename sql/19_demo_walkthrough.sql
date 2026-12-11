-- =====================================================================
-- 19_demo_walkthrough.sql     
-- Users: 1 admin_user | 2 officer_user | 3 technician_user | 4 citizen_user | 5 inactive_officer
-- =====================================================================
SET SERVEROUTPUT ON

---- 1. THE MENU, each role sees only its own actions
EXEC pkg_app.help(4);
EXEC pkg_app.help(2);
EXEC pkg_app.help(3);
EXEC pkg_app.help(1);

---- 2. CITIZEN (user 4)
EXEC pkg_app.show_sector(4, 'Kacyiru');
EXEC pkg_app.area_report(4, 41510);
EXEC pkg_app.follow_area(4, 41510);
EXEC pkg_app.my_areas(4);

---- 3. THE RULES STOP THE WRONG ACTIONS
EXEC pkg_app.open_alerts(4);
EXEC pkg_app.show_sector(4, 'Atlantis');
EXEC pkg_app.help(5);

---- 4. ENVIRONMENT OFFICER (user 2)
EXEC pkg_app.open_alerts(2, 5);
VARIABLE alert_id NUMBER
BEGIN
  SELECT MIN(alert_id) INTO :alert_id FROM alerts WHERE status = 'OPEN';
END;
/
EXEC pkg_app.close_alert(2, :alert_id);
EXEC pkg_app.ack_alert(2, :alert_id);
EXEC pkg_app.close_alert(2, :alert_id);
EXEC pkg_app.close_alert(2, :alert_id);

---- 5. THRESHOLDS (officer)
EXEC pkg_app.set_threshold(2, 4, 60);
EXEC pkg_app.set_threshold(2, 4, 200);
EXEC pkg_app.set_threshold(2, 9, 60);
EXEC pkg_app.set_threshold(2, 4, 55.5);

---- 6. SENSOR TECHNICIAN (user 3)
EXEC pkg_app.load_report(3);
EXEC pkg_app.rejects_report(3);
EXEC pkg_app.sensors(3);
EXEC pkg_app.flag_sensor(3, 1, 'FAULTY');
EXEC pkg_app.flag_sensor(3, 1, 'ACTIVE');
EXEC pkg_app.list_users(3);

---- 7. ADMINISTRATOR (user 1)
EXEC pkg_app.list_users(1);
EXEC pkg_app.create_user(1, 'grace_citizen', 'Grace uwamahoro', 'CITIZEN');
EXEC pkg_app.create_user(1, 'new_person', 'New Person', 'BOSS');
EXEC pkg_app.change_role(1, 6, 'ENV_OFFICER');
EXEC pkg_app.change_role(1, 1, 'CITIZEN');
EXEC pkg_app.set_user_status(21, 6, 'INACTIVE');
EXEC pkg_app.list_users(1);

---- 8. THE HISTORY: who did what, when. The newest 15 entries
SELECT a.changed_at, u.username AS changed_by, a.action, a.table_name, a.record_id, a.old_value, a.new_value
  FROM audit_log a
  LEFT JOIN app_users u ON u.user_id = a.changed_by
 ORDER BY a.audit_id DESC
 FETCH FIRST 15 ROWS ONLY;
