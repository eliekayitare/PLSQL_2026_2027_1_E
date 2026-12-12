WHENEVER SQLERROR EXIT SQL.SQLCODE ROLLBACK
SET SERVEROUTPUT ON

CREATE OR REPLACE PACKAGE land_demo_pkg AS
  PROCEDURE sp_list_gap_by_district;
  PROCEDURE sp_list_application_status;
  PROCEDURE sp_list_right_type_gap;
  PROCEDURE sp_run_positive_tests;
  PROCEDURE sp_run_negative_tests;
END land_demo_pkg;
/

CREATE OR REPLACE PACKAGE BODY land_demo_pkg AS
  PROCEDURE sp_list_gap_by_district IS
  BEGIN
    FOR r IN (SELECT * FROM vw_ai_registration_gap_by_district ORDER BY gap_percent DESC) LOOP
      DBMS_OUTPUT.PUT_LINE(r.district_name||' | parcels='||r.parcel_count||
        ' | gap='||r.gap_parcel_count||' | percent='||r.gap_percent);
    END LOOP;
  END;

  PROCEDURE sp_list_application_status IS
  BEGIN
    FOR r IN (SELECT * FROM vw_ai_application_status ORDER BY district_name,application_status) LOOP
      DBMS_OUTPUT.PUT_LINE(r.district_name||' | '||r.application_status||' | '||r.application_count);
    END LOOP;
  END;

  PROCEDURE sp_list_right_type_gap IS
  BEGIN
    FOR r IN (SELECT * FROM vw_ai_right_type_gap ORDER BY unregistered_count DESC) LOOP
      DBMS_OUTPUT.PUT_LINE(r.land_right_type||' | total='||r.parcel_count||
        ' | unregistered='||r.unregistered_count);
    END LOOP;
  END;

  PROCEDURE sp_run_positive_tests IS
    l_count NUMBER;
  BEGIN
    SELECT COUNT(*) INTO l_count
    FROM vw_ai_registration_gap_by_district;
    DBMS_OUTPUT.PUT_LINE('Positive test: read-only AI gap view returned '||
      l_count||' district rows');
  END;

  PROCEDURE sp_run_negative_tests IS
  BEGIN
    BEGIN
      UPDATE audit_log SET new_value='tamper' WHERE audit_id=1;
      DBMS_OUTPUT.PUT_LINE('Negative test FAILED');
    EXCEPTION WHEN OTHERS THEN
      DBMS_OUTPUT.PUT_LINE('Negative test passed: '||SQLERRM);
    END;
  END;
END land_demo_pkg;
/
