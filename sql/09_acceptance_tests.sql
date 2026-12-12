WHENEVER SQLERROR EXIT SQL.SQLCODE ROLLBACK
SET SERVEROUTPUT ON

DECLARE
  l_landholder NUMBER;
  l_officer NUMBER;
  l_admin NUMBER;
  l_ai NUMBER;
  l_parcel VARCHAR2(30);
  l_district NUMBER;
  l_application NUMBER;
  l_status VARCHAR2(30);
BEGIN
  MERGE INTO users u
  USING (SELECT 'TEST_LANDHOLDER' username,(SELECT role_id FROM roles WHERE role_name='LANDHOLDER') role_id FROM dual) s
  ON (u.username=s.username)
  WHEN MATCHED THEN UPDATE SET account_status='ACTIVE',role_id=s.role_id
  WHEN NOT MATCHED THEN INSERT(username,full_name,role_id,account_status)
    VALUES(s.username,'Test Landholder',s.role_id,'ACTIVE');
  SELECT user_id INTO l_landholder FROM users WHERE username='TEST_LANDHOLDER';

  MERGE INTO users u
  USING (SELECT 'TEST_OFFICER' username,(SELECT role_id FROM roles WHERE role_name='OFFICER') role_id FROM dual) s
  ON (u.username=s.username)
  WHEN MATCHED THEN UPDATE SET account_status='ACTIVE',role_id=s.role_id
  WHEN NOT MATCHED THEN INSERT(username,full_name,role_id,account_status)
    VALUES(s.username,'Test Registration Officer',s.role_id,'ACTIVE');
  SELECT user_id INTO l_officer FROM users WHERE username='TEST_OFFICER';

  MERGE INTO users u
  USING (SELECT 'TEST_ADMIN' username,(SELECT role_id FROM roles WHERE role_name='ADMIN') role_id FROM dual) s
  ON (u.username=s.username)
  WHEN MATCHED THEN UPDATE SET account_status='ACTIVE',role_id=s.role_id
  WHEN NOT MATCHED THEN INSERT(username,full_name,role_id,account_status)
    VALUES(s.username,'Test Administrator',s.role_id,'ACTIVE');
  SELECT user_id INTO l_admin FROM users WHERE username='TEST_ADMIN';

  MERGE INTO users u
  USING (SELECT 'TEST_AI' username,(SELECT role_id FROM roles WHERE role_name='AI_ANALYST') role_id FROM dual) s
  ON (u.username=s.username)
  WHEN MATCHED THEN UPDATE SET account_status='ACTIVE',role_id=s.role_id
  WHEN NOT MATCHED THEN INSERT(username,full_name,role_id,account_status)
    VALUES(s.username,'Test AI Analyst',s.role_id,'ACTIVE');
  SELECT user_id INTO l_ai FROM users WHERE username='TEST_AI';

  SELECT p.parcel_id,d.district_id
    INTO l_parcel,l_district
  FROM land_parcels p
  JOIN sectors s ON s.sector_id=p.sector_id
  JOIN districts d ON d.district_id=s.district_id
  WHERE p.current_status='UNREGISTERED'
  FETCH FIRST 1 ROWS ONLY;

  UPDATE users SET assigned_district_id=l_district
  WHERE user_id=l_officer;

  registration_pkg.sp_submit_application(
    l_landholder,l_parcel,'inheritance',25);
  SELECT application_id INTO l_application
  FROM registration_applications
  WHERE parcel_id=l_parcel AND applicant_user_id=l_landholder
  ORDER BY application_id DESC FETCH FIRST 1 ROWS ONLY;

  registration_pkg.sp_review_application(
    l_officer,l_application,'APPROVE');
  SELECT current_status INTO l_status
  FROM land_parcels WHERE parcel_id=l_parcel;

  DBMS_OUTPUT.PUT_LINE('POSITIVE: application approved; parcel status='||l_status);

  BEGIN
    UPDATE users SET account_status='INACTIVE' WHERE user_id=l_landholder;
    registration_pkg.sp_submit_application(
      l_landholder,l_parcel,'inheritance',25);
    DBMS_OUTPUT.PUT_LINE('NEGATIVE FAILED: inactive user submitted');
  EXCEPTION
    WHEN OTHERS THEN
      DBMS_OUTPUT.PUT_LINE('NEGATIVE PASSED: inactive user blocked ('||
        SUBSTR(SQLERRM,1,100)||')');
  END;
  UPDATE users SET account_status='ACTIVE' WHERE user_id=l_landholder;

  BEGIN
    INSERT INTO disputes(parcel_id,dispute_status)
    VALUES(l_parcel,'OPEN');
    DBMS_OUTPUT.PUT_LINE('NEGATIVE: open dispute test prepared');
  EXCEPTION
    WHEN OTHERS THEN
      DBMS_OUTPUT.PUT_LINE('NEGATIVE FAILED: dispute insert');
  END;

  BEGIN
    UPDATE audit_log SET new_value='tampered'
    WHERE audit_id=(SELECT MIN(audit_id) FROM audit_log);
    DBMS_OUTPUT.PUT_LINE('NEGATIVE FAILED: audit log updated');
  EXCEPTION
    WHEN OTHERS THEN
      DBMS_OUTPUT.PUT_LINE('NEGATIVE PASSED: audit immutable ('||
        SUBSTR(SQLERRM,1,100)||')');
  END;

  COMMIT;
END;
/
