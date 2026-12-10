-- =====================================================================
-- 03_seed_data.sql        run as AIR_QUALITY
-- Start data: roles, test users, and the air quality levels
-- =====================================================================

INSERT INTO roles (role_name, description) VALUES ('ADMIN', 'Creates users, assigns roles, activates or deactivates accounts');
INSERT INTO roles (role_name, description) VALUES ('ENV_OFFICER', 'Reviews and closes alerts, manages the pollution thresholds');
INSERT INTO roles (role_name, description) VALUES ('SENSOR_TECHNICIAN', 'Manages sensors, runs the data load, reviews rejected readings');
INSERT INTO roles (role_name, description) VALUES ('CITIZEN', 'Views air quality and health advice, subscribes to alerts');

INSERT INTO app_users (username, full_name, role_id)
  SELECT 'admin_user', 'Admin User', role_id FROM roles WHERE role_name = 'ADMIN';
INSERT INTO app_users (username, full_name, role_id)
  SELECT 'officer_user', 'Environment Officer', role_id FROM roles WHERE role_name = 'ENV_OFFICER';
INSERT INTO app_users (username, full_name, role_id)
  SELECT 'technician_user', 'Sensor Technician', role_id FROM roles WHERE role_name = 'SENSOR_TECHNICIAN';
INSERT INTO app_users (username, full_name, role_id)
  SELECT 'citizen_user', 'Citizen', role_id FROM roles WHERE role_name = 'CITIZEN';
INSERT INTO app_users (username, full_name, role_id, status)
  SELECT 'inactive_officer', 'Inactive Officer', role_id, 'INACTIVE' FROM roles WHERE role_name = 'ENV_OFFICER';
-- user ids: 1 admin, 2 officer, 3 technician, 4 citizen, 5 inactive officer

-- EPA PM2.5 Air Quality Index levels (2024 update). A level starts at pm25_min.
-- Note: EPA defines them for 24-hour averages; we use them on hourly averages as a simple guide.
INSERT INTO aqi_categories (alert_level, category_name, pm25_min, range_text, health_advice) VALUES
  (1, 'Good', 0, '0.0 - 9.0', 'Air quality is good. A great day to be active outside.');
INSERT INTO aqi_categories (alert_level, category_name, pm25_min, range_text, health_advice) VALUES
  (2, 'Moderate', 9.1, '9.1 - 35.4', 'Acceptable. Unusually sensitive people should consider shorter or lighter outdoor exertion.');
INSERT INTO aqi_categories (alert_level, category_name, pm25_min, range_text, health_advice) VALUES
  (3, 'Unhealthy for Sensitive Groups', 35.5, '35.5 - 55.4', 'Children, older adults and people with asthma or lung disease should reduce long or intense outdoor activity.');
INSERT INTO aqi_categories (alert_level, category_name, pm25_min, range_text, health_advice) VALUES
  (4, 'Unhealthy', 55.5, '55.5 - 125.4', 'Everyone should reduce long or intense outdoor activity. Sensitive groups should avoid it.');
INSERT INTO aqi_categories (alert_level, category_name, pm25_min, range_text, health_advice) VALUES
  (5, 'Very Unhealthy', 125.5, '125.5 - 225.4', 'Everyone should avoid long or intense outdoor activity. Sensitive groups should stay indoors.');
INSERT INTO aqi_categories (alert_level, category_name, pm25_min, range_text, health_advice) VALUES
  (6, 'Hazardous', 225.5, '225.5 and above', 'Health emergency. Everyone should avoid all outdoor physical activity.');

COMMIT;



