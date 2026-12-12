WHENEVER SQLERROR EXIT SQL.SQLCODE ROLLBACK
SET DEFINE OFF

ALTER TABLE users ADD (
  app_password_salt VARCHAR2(32),
  app_password_hash VARCHAR2(64)
);

CREATE OR REPLACE PACKAGE web_auth_pkg AS
  FUNCTION fn_password_salt(p_username VARCHAR2) RETURN VARCHAR2;
  FUNCTION fn_authenticate(p_username VARCHAR2,p_password_hash VARCHAR2) RETURN NUMBER;
  FUNCTION fn_role_name(p_user_id NUMBER) RETURN VARCHAR2;
  FUNCTION fn_display_name(p_user_id NUMBER) RETURN VARCHAR2;
  FUNCTION fn_district_id(p_user_id NUMBER) RETURN NUMBER;
END web_auth_pkg;
/

CREATE OR REPLACE PACKAGE BODY web_auth_pkg AS
  FUNCTION fn_password_salt(p_username VARCHAR2) RETURN VARCHAR2 IS
    l_salt users.app_password_salt%TYPE;
  BEGIN
    SELECT app_password_salt INTO l_salt
    FROM users
    WHERE UPPER(username)=UPPER(TRIM(p_username))
      AND account_status='ACTIVE'
      AND app_password_hash IS NOT NULL;
    RETURN l_salt;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN RETURN NULL;
  END;

  FUNCTION fn_authenticate(p_username VARCHAR2,p_password_hash VARCHAR2) RETURN NUMBER IS
    l_user_id NUMBER;
  BEGIN
    SELECT user_id INTO l_user_id
    FROM users
    WHERE UPPER(username)=UPPER(TRIM(p_username))
      AND account_status='ACTIVE'
      AND app_password_hash=p_password_hash;
    RETURN l_user_id;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN RETURN 0;
  END;

  FUNCTION fn_role_name(p_user_id NUMBER) RETURN VARCHAR2 IS
    l_role roles.role_name%TYPE;
  BEGIN
    SELECT r.role_name INTO l_role
    FROM users u JOIN roles r ON r.role_id=u.role_id
    WHERE u.user_id=p_user_id AND u.account_status='ACTIVE';
    RETURN l_role;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN RETURN NULL;
  END;

  FUNCTION fn_display_name(p_user_id NUMBER) RETURN VARCHAR2 IS
    l_name users.full_name%TYPE;
  BEGIN
    SELECT NVL(full_name,username) INTO l_name
    FROM users WHERE user_id=p_user_id AND account_status='ACTIVE';
    RETURN l_name;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN RETURN NULL;
  END;

  FUNCTION fn_district_id(p_user_id NUMBER) RETURN NUMBER IS
    l_district users.assigned_district_id%TYPE;
  BEGIN
    SELECT assigned_district_id INTO l_district
    FROM users WHERE user_id=p_user_id AND account_status='ACTIVE';
    RETURN l_district;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN RETURN NULL;
  END;
END web_auth_pkg;
/

CREATE OR REPLACE VIEW vw_web_parcels AS
SELECT p.parcel_id,d.district_id,d.district_name,s.sector_name,
       p.current_status,lrt.type_name land_right_type
FROM land_parcels p
JOIN sectors s ON s.sector_id=p.sector_id
JOIN districts d ON d.district_id=s.district_id
JOIN land_right_types lrt ON lrt.land_right_type_id=p.land_right_type_id;

CREATE OR REPLACE VIEW vw_web_my_applications AS
SELECT a.application_id,a.applicant_user_id,a.parcel_id,a.evidence_type,
       a.application_status,a.submitted_at,a.review_deadline,
       d.district_name,s.sector_name,p.current_status parcel_status
FROM registration_applications a
JOIN land_parcels p ON p.parcel_id=a.parcel_id
JOIN sectors s ON s.sector_id=p.sector_id
JOIN districts d ON d.district_id=s.district_id;

CREATE OR REPLACE VIEW vw_web_officer_queue AS
SELECT a.application_id,a.parcel_id,a.evidence_type,a.occupation_years,
       a.application_status,a.submitted_at,a.review_deadline,
       d.district_id,d.district_name,s.sector_name,p.current_status parcel_status
FROM registration_applications a
JOIN land_parcels p ON p.parcel_id=a.parcel_id
JOIN sectors s ON s.sector_id=p.sector_id
JOIN districts d ON d.district_id=s.district_id;

CREATE OR REPLACE VIEW vw_web_awareness AS
SELECT notice_id,target_role,title,message,published_at
FROM awareness_notices;

COMMIT;
