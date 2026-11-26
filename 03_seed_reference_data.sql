-- =====================================================================
-- AIRSURE RWANDA - DONNÉES DE RÉFÉRENCE (ROLES, PERMISSIONS, RÉFÉRENTIELS)
-- =====================================================================

-- 1. Rôles
INSERT INTO roles (role_id, role_code, role_name)
VALUES (seq_roles.NEXTVAL, 'CITIZEN', 'Citizen Viewer');

INSERT INTO roles (role_id, role_code, role_name)
VALUES (seq_roles.NEXTVAL, 'OFFICER', 'Environmental Officer');

INSERT INTO roles (role_id, role_code, role_name)
VALUES (seq_roles.NEXTVAL, 'ADMIN', 'System Administrator');

-- 2. Permissions par rôle
INSERT INTO role_permissions (permission_id, role_id, action_code, is_allowed)
SELECT seq_role_permissions.NEXTVAL, role_id, 'VIEW_READINGS', 'Y'
FROM roles WHERE role_code IN ('CITIZEN', 'OFFICER', 'ADMIN');

INSERT INTO role_permissions (permission_id, role_id, action_code, is_allowed)
SELECT seq_role_permissions.NEXTVAL, role_id, 'LOAD_DATA', 'Y'
FROM roles WHERE role_code IN ('OFFICER', 'ADMIN');

INSERT INTO role_permissions (permission_id, role_id, action_code, is_allowed)
SELECT seq_role_permissions.NEXTVAL, role_id, 'APPROVE_READING', 'Y'
FROM roles WHERE role_code IN ('OFFICER', 'ADMIN');

INSERT INTO role_permissions (permission_id, role_id, action_code, is_allowed)
SELECT seq_role_permissions.NEXTVAL, role_id, 'RESOLVE_ALERT', 'Y'
FROM roles WHERE role_code IN ('OFFICER', 'ADMIN');

INSERT INTO role_permissions (permission_id, role_id, action_code, is_allowed)
SELECT seq_role_permissions.NEXTVAL, role_id, 'MANAGE_USERS', 'Y'
FROM roles WHERE role_code = 'ADMIN';

-- 3. Utilisateurs applicatifs
INSERT INTO app_users (user_id, role_id, username, full_name, account_status)
SELECT seq_app_users.NEXTVAL, role_id, 'bintou_admin', 'Bintou Adam Abakar', 'ACTIVE'
FROM roles WHERE role_code = 'ADMIN';

INSERT INTO app_users (user_id, role_id, username, full_name, account_status)
SELECT seq_app_users.NEXTVAL, role_id, 'officer_kigali', 'Claudine Uwimana', 'ACTIVE'
FROM roles WHERE role_code = 'OFFICER';

INSERT INTO app_users (user_id, role_id, username, full_name, account_status)
SELECT seq_app_users.NEXTVAL, role_id, 'citizen_rwanda', 'Eric Ndayisaba', 'ACTIVE'
FROM roles WHERE role_code = 'CITIZEN';

INSERT INTO app_users (user_id, role_id, username, full_name, account_status)
SELECT seq_app_users.NEXTVAL, role_id, 'officer_inactive', 'Jean Mugisha', 'INACTIVE'
FROM roles WHERE role_code = 'OFFICER';

-- 4. Unités de mesure
INSERT INTO units (unit_id, unit_symbol, unit_name)
VALUES (seq_units.NEXTVAL, 'ug/m3', 'Micrograms per cubic meter');

INSERT INTO units (unit_id, unit_symbol, unit_name)
VALUES (seq_units.NEXTVAL, 'ppm', 'Parts per million');

-- 5. Polluants et seuils
INSERT INTO pollutants (pollutant_id, pollutant_code, pollutant_name, warn_threshold, crit_threshold, max_physical)
VALUES (seq_pollutants.NEXTVAL, 'PM25', 'Fine Particulate Matter (PM2.5)', 35, 75, 1000);

INSERT INTO pollutants (pollutant_id, pollutant_code, pollutant_name, warn_threshold, crit_threshold, max_physical)
VALUES (seq_pollutants.NEXTVAL, 'PM10', 'Inhalable Coarse Particles (PM10)', 50, 150, 1500);

INSERT INTO pollutants (pollutant_id, pollutant_code, pollutant_name, warn_threshold, crit_threshold, max_physical)
VALUES (seq_pollutants.NEXTVAL, 'NO2', 'Nitrogen Dioxide (NO2)', 80, 200, 1000);

INSERT INTO pollutants (pollutant_id, pollutant_code, pollutant_name, warn_threshold, crit_threshold, max_physical)
VALUES (seq_pollutants.NEXTVAL, 'O3', 'Ground-level Ozone (O3)', 100, 180, 1000);

-- 6. Régions / Provinces du Rwanda
INSERT INTO regions (region_id, region_code, region_name, country_name)
VALUES (seq_regions.NEXTVAL, 'KGL', 'Kigali City', 'Rwanda');

INSERT INTO regions (region_id, region_code, region_name, country_name)
VALUES (seq_regions.NEXTVAL, 'EST', 'Eastern Province', 'Rwanda');

INSERT INTO regions (region_id, region_code, region_name, country_name)
VALUES (seq_regions.NEXTVAL, 'WST', 'Western Province', 'Rwanda');

INSERT INTO regions (region_id, region_code, region_name, country_name)
VALUES (seq_regions.NEXTVAL, 'NTH', 'Northern Province', 'Rwanda');

INSERT INTO regions (region_id, region_code, region_name, country_name)
VALUES (seq_regions.NEXTVAL, 'STH', 'Southern Province', 'Rwanda');

-- 7. Zones et stations de surveillance
INSERT INTO zones (zone_id, region_id, zone_name, zone_type, latitude, longitude)
SELECT seq_zones.NEXTVAL, region_id, 'Kicukiro Commercial Hub', 'URBAN', -1.976500, 30.092500
FROM regions WHERE region_code = 'KGL';

INSERT INTO zones (zone_id, region_id, zone_name, zone_type, latitude, longitude)
SELECT seq_zones.NEXTVAL, region_id, 'Nyarugenge Central Corridor', 'INDUSTRIAL', -1.944100, 30.061900
FROM regions WHERE region_code = 'KGL';

INSERT INTO zones (zone_id, region_id, zone_name, zone_type, latitude, longitude)
SELECT seq_zones.NEXTVAL, region_id, 'Rubavu Border Basin', 'SUBURBAN', -1.702800, 29.256400
FROM regions WHERE region_code = 'WST';

INSERT INTO zones (zone_id, region_id, zone_name, zone_type, latitude, longitude)
SELECT seq_zones.NEXTVAL, region_id, 'Musanze Highland Valley', 'RURAL', -1.499800, 29.634900
FROM regions WHERE region_code = 'NTH';

INSERT INTO stations (station_id, zone_id, station_code, station_name, status)
SELECT seq_stations.NEXTVAL, zone_id, 'ST-KGL-01', 'Kicukiro Air Station', 'ACTIVE'
FROM zones WHERE zone_name = 'Kicukiro Commercial Hub';

INSERT INTO stations (station_id, zone_id, station_code, station_name, status)
SELECT seq_stations.NEXTVAL, zone_id, 'ST-KGL-02', 'Nyarugenge Traffic Station', 'ACTIVE'
FROM zones WHERE zone_name = 'Nyarugenge Central Corridor';

INSERT INTO stations (station_id, zone_id, station_code, station_name, status)
SELECT seq_stations.NEXTVAL, zone_id, 'ST-WST-01', 'Rubavu Lake Station', 'ACTIVE'
FROM zones WHERE zone_name = 'Rubavu Border Basin';

INSERT INTO stations (station_id, zone_id, station_code, station_name, status)
SELECT seq_stations.NEXTVAL, zone_id, 'ST-NTH-01', 'Musanze Ridge Station', 'ACTIVE'
FROM zones WHERE zone_name = 'Musanze Highland Valley';

COMMIT;