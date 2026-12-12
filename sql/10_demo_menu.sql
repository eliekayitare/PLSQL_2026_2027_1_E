WHENEVER SQLERROR EXIT SQL.SQLCODE ROLLBACK
SET SERVEROUTPUT ON SIZE UNLIMITED

CREATE OR REPLACE PACKAGE land_menu_pkg AS
  PROCEDURE sp_show_gap_report;
  PROCEDURE sp_show_application_report;
  PROCEDURE sp_show_right_type_report;
  PROCEDURE sp_show_dispute_report;
  PROCEDURE sp_show_prediction_report;
  PROCEDURE sp_show_etl_counts;
  PROCEDURE sp_run_normal_demo(p_actor NUMBER);
  PROCEDURE sp_submit_application(
    p_actor NUMBER,p_parcel VARCHAR2,p_evidence VARCHAR2,p_occupation NUMBER);
  PROCEDURE sp_review_application(
    p_actor NUMBER,p_application NUMBER,p_decision VARCHAR2,p_reason VARCHAR2 DEFAULT NULL);
  PROCEDURE sp_resolve_dispute(p_actor NUMBER,p_dispute NUMBER);
  PROCEDURE sp_set_parameter(p_actor NUMBER,p_name VARCHAR2,p_value VARCHAR2);
  PROCEDURE sp_set_user_account(
    p_actor NUMBER,p_target_user NUMBER,p_role VARCHAR2,p_status VARCHAR2,
    p_district NUMBER DEFAULT NULL);
END land_menu_pkg;
/

CREATE OR REPLACE PACKAGE BODY land_menu_pkg AS
  PROCEDURE sp_show_gap_report IS
  BEGIN
    DBMS_OUTPUT.PUT_LINE('DISTRICT REGISTRATION GAP');
    FOR r IN (SELECT * FROM vw_ai_registration_gap_by_district
              ORDER BY gap_percent DESC NULLS LAST) LOOP
      DBMS_OUTPUT.PUT_LINE(RPAD(r.district_name,20)||' gap='||
        LPAD(NVL(TO_CHAR(r.gap_percent,'FM990.00'),'-'),8)||'%');
    END LOOP;
  END;

  PROCEDURE sp_show_application_report IS
  BEGIN
    DBMS_OUTPUT.PUT_LINE('APPLICATION STATUS');
    FOR r IN (SELECT * FROM vw_ai_application_status
              ORDER BY district_name,application_status) LOOP
      DBMS_OUTPUT.PUT_LINE(RPAD(r.district_name,20)||' '||
        RPAD(r.application_status,12)||r.application_count);
    END LOOP;
  END;

  PROCEDURE sp_show_right_type_report IS
  BEGIN
    DBMS_OUTPUT.PUT_LINE('LAND-RIGHT TYPE GAP');
    FOR r IN (SELECT * FROM vw_ai_right_type_gap
              ORDER BY unregistered_count DESC) LOOP
      DBMS_OUTPUT.PUT_LINE(RPAD(r.land_right_type,16)||' total='||
        r.parcel_count||' unregistered='||r.unregistered_count);
    END LOOP;
  END;

  PROCEDURE sp_show_dispute_report IS
  BEGIN
    DBMS_OUTPUT.PUT_LINE('DISPUTE PRESSURE');
    FOR r IN (SELECT * FROM vw_ai_dispute_pressure
              ORDER BY open_disputes DESC) LOOP
      DBMS_OUTPUT.PUT_LINE(RPAD(r.district_name,20)||' open='||
        r.open_disputes||' resolved='||r.resolved_disputes);
    END LOOP;
  END;

  PROCEDURE sp_show_prediction_report IS
  BEGIN
    DBMS_OUTPUT.PUT_LINE('STORED PREDICTED REGISTRATION SHARES');
    FOR r IN (SELECT * FROM vw_ai_prediction
              ORDER BY district_name,prediction_year) LOOP
      DBMS_OUTPUT.PUT_LINE(RPAD(r.district_name,20)||' year='||
        r.prediction_year||' baseline='||r.baseline_share||
        ' linear='||r.linear_share);
    END LOOP;
  END;

  PROCEDURE sp_show_etl_counts IS
    l_staging NUMBER;
    l_clean NUMBER;
    l_rejected NUMBER;
    l_parcels NUMBER;
  BEGIN
    SELECT COUNT(*) INTO l_staging FROM stg_raw_land_data;
    SELECT COUNT(*) INTO l_clean FROM stg_raw_land_data
    WHERE validation_status='CLEAN';
    SELECT COUNT(*) INTO l_rejected FROM etl_reject_log;
    SELECT COUNT(*) INTO l_parcels FROM land_parcels;
    DBMS_OUTPUT.PUT_LINE('SOURCE/ORACLE ETL COUNTS');
    DBMS_OUTPUT.PUT_LINE('staging='||l_staging);
    DBMS_OUTPUT.PUT_LINE('clean='||l_clean);
    DBMS_OUTPUT.PUT_LINE('rejected='||l_rejected);
    DBMS_OUTPUT.PUT_LINE('parcels='||l_parcels);
  END;

  PROCEDURE sp_run_normal_demo(p_actor NUMBER) IS
  BEGIN
    IF NOT land_utils_pkg.fn_is_active_user(p_actor,'ADMIN') THEN
      RAISE_APPLICATION_ERROR(-20001,'User must be ACTIVE and authorized');
    END IF;
    sp_show_gap_report;
    sp_show_application_report;
    sp_show_right_type_report;
    sp_show_dispute_report;
    sp_show_prediction_report;
    sp_show_etl_counts;
  END;

  PROCEDURE sp_submit_application(
    p_actor NUMBER,p_parcel VARCHAR2,p_evidence VARCHAR2,p_occupation NUMBER) IS
  BEGIN
    registration_pkg.sp_submit_application(
      p_actor,p_parcel,p_evidence,p_occupation);
    DBMS_OUTPUT.PUT_LINE('Application submitted for officer review.');
  END;

  PROCEDURE sp_review_application(
    p_actor NUMBER,p_application NUMBER,p_decision VARCHAR2,p_reason VARCHAR2 DEFAULT NULL) IS
  BEGIN
    registration_pkg.sp_review_application(
      p_actor,p_application,p_decision,p_reason);
    DBMS_OUTPUT.PUT_LINE('Application review recorded.');
  END;

  PROCEDURE sp_resolve_dispute(p_actor NUMBER,p_dispute NUMBER) IS
  BEGIN
    registration_pkg.sp_resolve_dispute(p_actor,p_dispute);
    DBMS_OUTPUT.PUT_LINE('Dispute resolved.');
  END;

  PROCEDURE sp_set_parameter(p_actor NUMBER,p_name VARCHAR2,p_value VARCHAR2) IS
  BEGIN
    land_utils_pkg.sp_set_parameter(p_actor,p_name,p_value);
    DBMS_OUTPUT.PUT_LINE('System parameter updated.');
  END;

  PROCEDURE sp_set_user_account(
    p_actor NUMBER,p_target_user NUMBER,p_role VARCHAR2,p_status VARCHAR2,
    p_district NUMBER DEFAULT NULL) IS
  BEGIN
    land_utils_pkg.sp_set_user_account(
      p_actor,p_target_user,p_role,p_status,p_district);
    DBMS_OUTPUT.PUT_LINE('User account updated.');
  END;
END land_menu_pkg;
/
