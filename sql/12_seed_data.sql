INSERT INTO roles (role_name, description) VALUES ('ADMIN', 'Manage users, roles and system settings');
INSERT INTO roles (role_name, description) VALUES ('PHARMACY_STAFF', 'Record stock, update quantities and dispense');
INSERT INTO roles (role_name, description) VALUES ('HEALTH_OFFICER', 'Monitor shortages, restrictions and reports');
INSERT INTO roles (role_name, description) VALUES ('PATIENT', 'View public availability and prescription requirements');

INSERT INTO pharmacies (pharmacy_name, district) VALUES ('Sample Pharmacy Kimironko', 'Gasabo');
INSERT INTO pharmacies (pharmacy_name, district) VALUES ('Sample Pharmacy Remera', 'Gasabo');
INSERT INTO pharmacies (pharmacy_name, district) VALUES ('Sample Pharmacy Kicukiro', 'Kicukiro');
INSERT INTO pharmacies (pharmacy_name, district) VALUES ('Sample Pharmacy Nyarugenge', 'Nyarugenge');

INSERT INTO suppliers (supplier_name, district) VALUES ('Sample Supplier A', 'Nyarugenge');
INSERT INTO suppliers (supplier_name, district) VALUES ('Sample Supplier B', 'Kicukiro');

INSERT INTO app_users (username, full_name, role_id, pharmacy_id)
SELECT 'admin1', 'Sample Administrator', role_id, NULL FROM roles WHERE role_name = 'ADMIN';

INSERT INTO app_users (username, full_name, role_id, pharmacy_id)
SELECT 'staff1', 'Sample Pharmacy Staff', r.role_id, p.pharmacy_id
FROM roles r, pharmacies p
WHERE r.role_name = 'PHARMACY_STAFF' AND p.pharmacy_name = 'Sample Pharmacy Kimironko';

INSERT INTO app_users (username, full_name, role_id, pharmacy_id)
SELECT 'officer1', 'Sample Health Officer', role_id, NULL FROM roles WHERE role_name = 'HEALTH_OFFICER';

INSERT INTO app_users (username, full_name, role_id, pharmacy_id)
SELECT 'patient1', 'Sample Patient', role_id, NULL FROM roles WHERE role_name = 'PATIENT';

INSERT INTO app_users (username, full_name, role_id, pharmacy_id, status)
SELECT 'staff_old', 'Sample Inactive Staff', r.role_id, p.pharmacy_id, 'INACTIVE'
FROM roles r, pharmacies p
WHERE r.role_name = 'PHARMACY_STAFF' AND p.pharmacy_name = 'Sample Pharmacy Remera';

COMMIT;

SELECT u.username, r.role_name, u.status
FROM app_users u JOIN roles r ON r.role_id = u.role_id
ORDER BY u.user_id;