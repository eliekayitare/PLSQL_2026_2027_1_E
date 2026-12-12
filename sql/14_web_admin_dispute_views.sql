WHENEVER SQLERROR EXIT SQL.SQLCODE ROLLBACK

DECLARE
  l_count NUMBER;
BEGIN
  SELECT COUNT(*) INTO l_count FROM user_tab_columns
  WHERE table_name='USERS' AND column_name='CHANGED_BY';
  IF l_count=0 THEN
    EXECUTE IMMEDIATE 'ALTER TABLE users ADD changed_by NUMBER';
  END IF;
  SELECT COUNT(*) INTO l_count FROM user_constraints
  WHERE constraint_name='FK_USER_CHANGED_BY';
  IF l_count=0 THEN
    EXECUTE IMMEDIATE
      'ALTER TABLE users ADD CONSTRAINT fk_user_changed_by '||
      'FOREIGN KEY (changed_by) REFERENCES users(user_id)';
  END IF;
END;
/

CREATE OR REPLACE VIEW vw_web_open_disputes AS
SELECT x.dispute_id,x.parcel_id,x.opened_at,d.district_id,d.district_name,
       s.sector_name,p.current_status parcel_status
FROM disputes x
JOIN land_parcels p ON p.parcel_id=x.parcel_id
JOIN sectors s ON s.sector_id=p.sector_id
JOIN districts d ON d.district_id=s.district_id
WHERE x.dispute_status='OPEN';

CREATE OR REPLACE VIEW vw_web_users AS
SELECT u.user_id,u.username,u.full_name,r.role_name,u.account_status,
       u.assigned_district_id,d.district_name
FROM users u
JOIN roles r ON r.role_id=u.role_id
LEFT JOIN districts d ON d.district_id=u.assigned_district_id;

CREATE OR REPLACE VIEW vw_web_system_parameters AS
SELECT parameter_name,parameter_value,updated_at
FROM system_parameters
WHERE parameter_name IN ('MIN_OCCUPATION_YEARS','APPLICATION_REVIEW_DAYS');

CREATE OR REPLACE VIEW vw_web_districts AS
SELECT district_id,district_name
FROM districts;

CREATE OR REPLACE TRIGGER trg_audit_user_accounts
AFTER UPDATE OF role_id,account_status,assigned_district_id ON users
FOR EACH ROW
DECLARE
  l_old_role roles.role_name%TYPE;
  l_new_role roles.role_name%TYPE;
BEGIN
  SELECT role_name INTO l_old_role FROM roles WHERE role_id=:OLD.role_id;
  SELECT role_name INTO l_new_role FROM roles WHERE role_id=:NEW.role_id;
  INSERT INTO audit_log(actor_user_id,action_type,table_name,record_key,old_value,new_value)
  VALUES(:NEW.changed_by,'UPDATE','USERS',TO_CHAR(:NEW.user_id),
         l_old_role||'|'||:OLD.account_status||'|'||
           NVL(TO_CHAR(:OLD.assigned_district_id),'NULL'),
         l_new_role||'|'||:NEW.account_status||'|'||
           NVL(TO_CHAR(:NEW.assigned_district_id),'NULL'));
END;
/
