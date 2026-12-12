WHENEVER SQLERROR EXIT SQL.SQLCODE ROLLBACK
SET SERVEROUTPUT ON

CREATE OR REPLACE PACKAGE land_utils_pkg AS
  FUNCTION fn_is_active_user(p_user_id NUMBER,p_role_name VARCHAR2 DEFAULT NULL)
    RETURN BOOLEAN;
  FUNCTION fn_check_evidence(p_evidence VARCHAR2,p_occupation NUMBER)
    RETURN BOOLEAN;
  PROCEDURE sp_set_parameter(p_actor NUMBER,p_name VARCHAR2,p_value VARCHAR2);
  PROCEDURE sp_set_user_account(
    p_actor NUMBER,p_target_user NUMBER,p_role VARCHAR2,p_status VARCHAR2,
    p_district NUMBER DEFAULT NULL);
END land_utils_pkg;
/

CREATE OR REPLACE PACKAGE BODY land_utils_pkg AS
  FUNCTION fn_is_active_user(p_user_id NUMBER,p_role_name VARCHAR2 DEFAULT NULL)
    RETURN BOOLEAN IS
    l_status users.account_status%TYPE;
    l_role roles.role_name%TYPE;
  BEGIN
    SELECT u.account_status,r.role_name
      INTO l_status,l_role
      FROM users u JOIN roles r ON r.role_id=u.role_id
     WHERE u.user_id=p_user_id;
    IF l_status<>'ACTIVE' THEN RETURN FALSE; END IF;
    IF p_role_name IS NOT NULL AND l_role<>p_role_name THEN RETURN FALSE; END IF;
    RETURN TRUE;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN RETURN FALSE;
  END;

  FUNCTION fn_check_evidence(p_evidence VARCHAR2,p_occupation NUMBER)
    RETURN BOOLEAN IS
    l_min NUMBER;
  BEGIN
    SELECT TO_NUMBER(parameter_value) INTO l_min
    FROM system_parameters
    WHERE parameter_name='MIN_OCCUPATION_YEARS';

    IF p_evidence IS NULL THEN RETURN FALSE; END IF;
    IF p_evidence='long_term_occupation' THEN
      RETURN p_occupation IS NOT NULL AND p_occupation>=l_min;
    END IF;
    RETURN p_evidence IN ('inheritance','family_gift');
  EXCEPTION
    WHEN NO_DATA_FOUND THEN RETURN FALSE;
  END;

  PROCEDURE sp_set_parameter(p_actor NUMBER,p_name VARCHAR2,p_value VARCHAR2) IS
    l_numeric_value NUMBER;
  BEGIN
    IF NOT fn_is_active_user(p_actor,'ADMIN') THEN
      RAISE_APPLICATION_ERROR(-20001,'User must be ACTIVE and authorized');
    END IF;
    IF p_name IS NULL OR p_value IS NULL
       OR p_name NOT IN ('MIN_OCCUPATION_YEARS','APPLICATION_REVIEW_DAYS')
       OR NOT REGEXP_LIKE(p_value,'^[0-9]+$') THEN
      RAISE_APPLICATION_ERROR(-20009,'Unsupported system parameter value');
    END IF;
    l_numeric_value := TO_NUMBER(p_value);
    IF (p_name='MIN_OCCUPATION_YEARS' AND l_numeric_value>100)
       OR (p_name='APPLICATION_REVIEW_DAYS' AND
           (l_numeric_value<1 OR l_numeric_value>365)) THEN
      RAISE_APPLICATION_ERROR(-20009,'System parameter is outside its allowed range');
    END IF;
    MERGE INTO system_parameters s
    USING (SELECT p_name name,p_value value FROM dual) x
    ON (s.parameter_name=x.name)
    WHEN MATCHED THEN UPDATE SET parameter_value=x.value,
      updated_by=p_actor,updated_at=SYSDATE
    WHEN NOT MATCHED THEN INSERT(parameter_name,parameter_value,updated_by)
      VALUES(x.name,x.value,p_actor);
  END;

  PROCEDURE sp_set_user_account(
    p_actor NUMBER,p_target_user NUMBER,p_role VARCHAR2,p_status VARCHAR2,
    p_district NUMBER DEFAULT NULL) IS
    l_target_role roles.role_id%TYPE;
    l_old_role roles.role_name%TYPE;
    l_target_status users.account_status%TYPE;
    l_active_admins NUMBER;
  BEGIN
    IF NOT fn_is_active_user(p_actor,'ADMIN') THEN
      RAISE_APPLICATION_ERROR(-20001,'User must be ACTIVE and authorized');
    END IF;
    IF p_role IS NULL OR p_status IS NULL
       OR UPPER(p_status) NOT IN ('ACTIVE','INACTIVE') THEN
      RAISE_APPLICATION_ERROR(-20009,'Invalid account status');
    END IF;
    SELECT role_id INTO l_target_role FROM roles
    WHERE role_name=UPPER(p_role);
    SELECT r.role_name,u.account_status INTO l_old_role,l_target_status
    FROM users u JOIN roles r ON r.role_id=u.role_id
    WHERE u.user_id=p_target_user;

    IF UPPER(p_role)='OFFICER' AND p_district IS NULL THEN
      RAISE_APPLICATION_ERROR(-20009,'An officer must have an assigned district');
    END IF;
    IF p_district IS NOT NULL THEN
      DECLARE
        l_count NUMBER;
      BEGIN
        SELECT COUNT(*) INTO l_count FROM districts WHERE district_id=p_district;
        IF l_count=0 THEN
          RAISE_APPLICATION_ERROR(-20009,'Assigned district does not exist');
        END IF;
      END;
    END IF;

    IF l_old_role='ADMIN' AND l_target_status='ACTIVE'
       AND (UPPER(p_role)<>'ADMIN' OR UPPER(p_status)<>'ACTIVE') THEN
      SELECT COUNT(*) INTO l_active_admins
      FROM users u JOIN roles r ON r.role_id=u.role_id
      WHERE r.role_name='ADMIN' AND u.account_status='ACTIVE'
        AND u.user_id<>p_target_user;
      IF l_active_admins=0 THEN
        RAISE_APPLICATION_ERROR(-20010,'The last active administrator cannot be disabled or demoted');
      END IF;
    END IF;

    UPDATE users
    SET role_id=l_target_role,
        account_status=UPPER(p_status),
        assigned_district_id=CASE WHEN UPPER(p_role)='OFFICER' THEN p_district ELSE NULL END,
        changed_by=p_actor
    WHERE user_id=p_target_user;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RAISE_APPLICATION_ERROR(-20011,'User or role was not found');
  END;
END land_utils_pkg;
/

CREATE OR REPLACE PACKAGE registration_pkg AS
  PROCEDURE sp_submit_application(
    p_actor NUMBER,p_parcel VARCHAR2,p_evidence VARCHAR2,p_occupation NUMBER);
  PROCEDURE sp_review_application(
    p_actor NUMBER,p_application NUMBER,p_decision VARCHAR2,p_reason VARCHAR2 DEFAULT NULL);
  PROCEDURE sp_resolve_dispute(p_actor NUMBER,p_dispute NUMBER);
  PROCEDURE sp_flag_overdue;
END registration_pkg;
/

CREATE OR REPLACE PACKAGE BODY registration_pkg AS
  PROCEDURE sp_submit_application(
    p_actor NUMBER,p_parcel VARCHAR2,p_evidence VARCHAR2,p_occupation NUMBER) IS
    l_status land_parcels.current_status%TYPE;
  BEGIN
    IF NOT land_utils_pkg.fn_is_active_user(p_actor,'LANDHOLDER') THEN
      RAISE_APPLICATION_ERROR(-20001,'User must be ACTIVE and authorized');
    END IF;
    BEGIN
      SELECT current_status INTO l_status
      FROM land_parcels WHERE parcel_id=p_parcel;
    EXCEPTION WHEN NO_DATA_FOUND THEN
      RAISE_APPLICATION_ERROR(-20007,'Parcel not found');
    END;
    IF l_status='REGISTERED' THEN
      RAISE_APPLICATION_ERROR(-20002,'Parcel is already registered');
    END IF;
    IF NOT land_utils_pkg.fn_check_evidence(p_evidence,p_occupation) THEN
      RAISE_APPLICATION_ERROR(-20003,'Insufficient evidence for registration');
    END IF;

    INSERT INTO registration_applications(
      parcel_id,applicant_user_id,evidence_type,occupation_years,
      application_status,submitted_at,review_deadline)
    VALUES(p_parcel,p_actor,p_evidence,p_occupation,'PENDING',SYSDATE,
      SYSDATE+TO_NUMBER((SELECT parameter_value FROM system_parameters
                         WHERE parameter_name='APPLICATION_REVIEW_DAYS')));
  END;

  PROCEDURE sp_review_application(
    p_actor NUMBER,p_application NUMBER,p_decision VARCHAR2,p_reason VARCHAR2 DEFAULT NULL) IS
    l_app registration_applications%ROWTYPE;
    l_district users.assigned_district_id%TYPE;
    l_parcel_district districts.district_id%TYPE;
  BEGIN
    IF NOT land_utils_pkg.fn_is_active_user(p_actor,'OFFICER') THEN
      RAISE_APPLICATION_ERROR(-20001,'User must be ACTIVE and authorized');
    END IF;
    SELECT * INTO l_app FROM registration_applications
    WHERE application_id=p_application;
    SELECT assigned_district_id INTO l_district FROM users WHERE user_id=p_actor;
    SELECT d.district_id INTO l_parcel_district
    FROM land_parcels p JOIN sectors s ON s.sector_id=p.sector_id
    JOIN districts d ON d.district_id=s.district_id
    WHERE p.parcel_id=l_app.parcel_id;
    IF l_district IS NULL OR l_district<>l_parcel_district THEN
      RAISE_APPLICATION_ERROR(-20005,'Officer not authorized or dispute open');
    END IF;
    DECLARE
      l_open_dispute NUMBER;
    BEGIN
      SELECT COUNT(*) INTO l_open_dispute
      FROM disputes
      WHERE parcel_id=l_app.parcel_id AND dispute_status='OPEN';
      IF l_open_dispute>0 THEN
      RAISE_APPLICATION_ERROR(-20005,'Officer not authorized or dispute open');
      END IF;
    END;
    IF UPPER(p_decision) NOT IN ('APPROVE','REJECT') THEN
      RAISE_APPLICATION_ERROR(-20008,'Invalid review decision');
    END IF;
    UPDATE registration_applications
       SET application_status=CASE UPPER(p_decision)
                                WHEN 'APPROVE' THEN 'APPROVED'
                                ELSE 'REJECTED' END,
           reviewed_by=p_actor,reviewed_at=SYSDATE,
           rejection_reason=CASE UPPER(p_decision)
                              WHEN 'APPROVE' THEN NULL ELSE p_reason END
     WHERE application_id=p_application;
  END;

  PROCEDURE sp_resolve_dispute(p_actor NUMBER,p_dispute NUMBER) IS
    l_actor_district NUMBER;
    l_dispute_district NUMBER;
  BEGIN
    IF NOT land_utils_pkg.fn_is_active_user(p_actor,'OFFICER') THEN
      RAISE_APPLICATION_ERROR(-20001,'User must be ACTIVE and authorized');
    END IF;
    SELECT assigned_district_id INTO l_actor_district
    FROM users WHERE user_id=p_actor;
    SELECT d.district_id INTO l_dispute_district
    FROM disputes x
    JOIN land_parcels p ON p.parcel_id=x.parcel_id
    JOIN sectors s ON s.sector_id=p.sector_id
    JOIN districts d ON d.district_id=s.district_id
    WHERE x.dispute_id=p_dispute;
    IF l_actor_district IS NULL OR l_actor_district<>l_dispute_district THEN
      RAISE_APPLICATION_ERROR(-20005,'Officer is not assigned to this district');
    END IF;
    UPDATE disputes SET dispute_status='RESOLVED',
      resolved_at=SYSDATE,resolved_by=p_actor
    WHERE dispute_id=p_dispute AND dispute_status='OPEN';
    IF SQL%ROWCOUNT=0 THEN
      RAISE_APPLICATION_ERROR(-20012,'Only an open dispute can be resolved');
    END IF;
  END;

  PROCEDURE sp_flag_overdue IS
  BEGIN
    UPDATE registration_applications
       SET application_status='OVERDUE'
     WHERE application_status='PENDING'
       AND review_deadline < TRUNC(SYSDATE);
    INSERT INTO overdue_alerts(application_id)
    SELECT application_id
    FROM registration_applications
    WHERE application_status='OVERDUE'
      AND NOT EXISTS(
        SELECT 1 FROM overdue_alerts oa
        WHERE oa.application_id=registration_applications.application_id);
  END;
END registration_pkg;
/

SHOW ERRORS;
