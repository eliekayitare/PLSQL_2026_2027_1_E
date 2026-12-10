-- PKG_UHIS_API (schema URUGO_API, phase 7): the ONE entry point for the interfaces,
-- Option B (pkg_uhis_cli) and the Electron app. Decision D21.
--
-- It contains no business logic: every procedure forwards to a URUGO package, which checks
-- the login, the ACTIVE status and the role, then does the work. Every read returns an
-- open cursor from URUGO.PKG_REPORTS. URUGO_API owns no table rights (D20), so this is also
-- the only door: there is nothing else an interface (or SQL Developer, connected as
-- URUGO_API) can reach.
-- Install as URUGO_API from the db folder:  sqlplus urugo_api@localhost:1521/XEPDB1 '@08_api/install_api.sql'

CREATE OR REPLACE PACKAGE pkg_uhis_api AS
  ------------------------------------------------------------------ session
  PROCEDURE login  (p_username VARCHAR2, p_password VARCHAR2);
  PROCEDURE logout;
  PROCEDURE change_password (p_old_password VARCHAR2, p_new_password VARCHAR2);
  FUNCTION  current_username RETURN VARCHAR2;          -- NULL when nobody is logged in
  FUNCTION  current_role     RETURN VARCHAR2;

  ------------------------------------------------------------------ actions
  PROCEDURE run_assessment;
  PROCEDURE create_scenario (p_name VARCHAR2, p_budget NUMBER,
                             p_share_health NUMBER, p_share_education NUMBER, p_share_water NUMBER,
                             p_weight_poor NUMBER, p_weight_health NUMBER, p_weight_water NUMBER,
                             p_scenario_id OUT NUMBER);
  PROCEDURE update_scenario (p_scenario_id NUMBER, p_budget NUMBER,
                             p_share_health NUMBER, p_share_education NUMBER, p_share_water NUMBER,
                             p_weight_poor NUMBER, p_weight_health NUMBER, p_weight_water NUMBER);
  PROCEDURE allocate        (p_scenario_id NUMBER);
  PROCEDURE submit          (p_scenario_id NUMBER);
  PROCEDURE approve         (p_scenario_id NUMBER);
  PROCEDURE reject          (p_scenario_id NUMBER, p_reason VARCHAR2);
  PROCEDURE new_version     (p_scenario_id NUMBER, p_new_id OUT NUMBER);
  PROCEDURE run_forecast;
  PROCEDURE create_user     (p_username VARCHAR2, p_password VARCHAR2, p_full_name VARCHAR2,
                             p_role VARCHAR2, p_district_code NUMBER DEFAULT NULL);
  PROCEDURE set_status      (p_username VARCHAR2, p_status VARCHAR2);
  PROCEDURE reset_password  (p_username VARCHAR2, p_new_password VARCHAR2);
  PROCEDURE delete_user     (p_username VARCHAR2);

  ------------------------------------------------------------------ reads (open cursors)
  FUNCTION district_need       RETURN SYS_REFCURSOR;
  FUNCTION scenarios           RETURN SYS_REFCURSOR;
  FUNCTION scenario_allocation (p_scenario_id NUMBER) RETURN SYS_REFCURSOR;
  FUNCTION compare_scenarios   (p_scenario_1 NUMBER, p_scenario_2 NUMBER,
                                p_scenario_3 NUMBER DEFAULT NULL) RETURN SYS_REFCURSOR;
  FUNCTION mutuelle            (p_q1 NUMBER DEFAULT NULL, p_q2 NUMBER DEFAULT NULL,
                                p_q3 NUMBER DEFAULT NULL, p_q4 NUMBER DEFAULT NULL,
                                p_q5 NUMBER DEFAULT NULL, p_max_subsidy NUMBER DEFAULT NULL)
                                RETURN SYS_REFCURSOR;
  FUNCTION connections         (p_budget NUMBER, p_service VARCHAR2 DEFAULT 'BOTH') RETURN SYS_REFCURSOR;
  FUNCTION support_by_quintile RETURN SYS_REFCURSOR;
  FUNCTION support_vs_need     RETURN SYS_REFCURSOR;
  FUNCTION forecast_accuracy   RETURN SYS_REFCURSOR;
  FUNCTION district_forecast   RETURN SYS_REFCURSOR;
  FUNCTION alerts              RETURN SYS_REFCURSOR;
  FUNCTION load_report         RETURN SYS_REFCURSOR;
  FUNCTION rejected_summary    (p_run_id NUMBER DEFAULT NULL) RETURN SYS_REFCURSOR;
  FUNCTION audit_log           (p_rows NUMBER DEFAULT 30) RETURN SYS_REFCURSOR;
  FUNCTION users               RETURN SYS_REFCURSOR;

  ------------------------------------------------------------------ Ask UHIS (phase 8)
  FUNCTION  ask (p_question VARCHAR2) RETURN CLOB;
  PROCEDURE warm_up;
  FUNCTION  ai_questions (p_rows NUMBER DEFAULT 20) RETURN SYS_REFCURSOR;

  -- data refresh (phase 9): ADMIN; status also AUDITOR
  PROCEDURE pipeline_run_now;
  PROCEDURE auto_load_on (p_every_minutes NUMBER DEFAULT 10);
  PROCEDURE auto_load_off;
  FUNCTION  pipeline_status RETURN SYS_REFCURSOR;
  FUNCTION  my_questions (p_rows NUMBER DEFAULT 10) RETURN SYS_REFCURSOR;   -- own chat history

  -- An error as a user should read it: the first line of SQLERRM without "ORA-20106: ".
  FUNCTION error_text (p_sqlerrm VARCHAR2) RETURN VARCHAR2;
END pkg_uhis_api;
/
SHOW ERRORS PACKAGE pkg_uhis_api

CREATE OR REPLACE PACKAGE BODY pkg_uhis_api AS

  PROCEDURE login (p_username VARCHAR2, p_password VARCHAR2) IS
  BEGIN urugo.pkg_security.login(p_username, p_password); END;
  PROCEDURE logout IS
  BEGIN urugo.pkg_security.logout; END;
  PROCEDURE change_password (p_old_password VARCHAR2, p_new_password VARCHAR2) IS
  BEGIN urugo.pkg_security.change_password(p_old_password, p_new_password); END;
  FUNCTION current_username RETURN VARCHAR2 IS
  BEGIN RETURN urugo.pkg_security.current_username; END;
  FUNCTION current_role RETURN VARCHAR2 IS
  BEGIN RETURN urugo.pkg_security.current_role; END;

  PROCEDURE run_assessment IS
  BEGIN urugo.pkg_assessment.assess_households; END;

  PROCEDURE create_scenario (p_name VARCHAR2, p_budget NUMBER,
                             p_share_health NUMBER, p_share_education NUMBER, p_share_water NUMBER,
                             p_weight_poor NUMBER, p_weight_health NUMBER, p_weight_water NUMBER,
                             p_scenario_id OUT NUMBER) IS
  BEGIN
    urugo.pkg_scenario.create_scenario(p_name, p_budget, p_share_health, p_share_education, p_share_water,
                                       p_weight_poor, p_weight_health, p_weight_water, p_scenario_id);
  END create_scenario;

  PROCEDURE update_scenario (p_scenario_id NUMBER, p_budget NUMBER,
                             p_share_health NUMBER, p_share_education NUMBER, p_share_water NUMBER,
                             p_weight_poor NUMBER, p_weight_health NUMBER, p_weight_water NUMBER) IS
  BEGIN
    urugo.pkg_scenario.update_scenario(p_scenario_id, p_budget, p_share_health, p_share_education,
                                       p_share_water, p_weight_poor, p_weight_health, p_weight_water);
  END update_scenario;

  PROCEDURE allocate (p_scenario_id NUMBER) IS
  BEGIN urugo.pkg_scenario.allocate(p_scenario_id); END;
  PROCEDURE submit (p_scenario_id NUMBER) IS
  BEGIN urugo.pkg_scenario.submit(p_scenario_id); END;
  PROCEDURE approve (p_scenario_id NUMBER) IS
  BEGIN urugo.pkg_scenario.approve(p_scenario_id); END;
  PROCEDURE reject (p_scenario_id NUMBER, p_reason VARCHAR2) IS
  BEGIN urugo.pkg_scenario.reject(p_scenario_id, p_reason); END;
  PROCEDURE new_version (p_scenario_id NUMBER, p_new_id OUT NUMBER) IS
  BEGIN urugo.pkg_scenario.new_version(p_scenario_id, p_new_id); END;
  PROCEDURE run_forecast IS
  BEGIN urugo.pkg_forecast.run_forecast; END;

  PROCEDURE create_user (p_username VARCHAR2, p_password VARCHAR2, p_full_name VARCHAR2,
                         p_role VARCHAR2, p_district_code NUMBER DEFAULT NULL) IS
  BEGIN urugo.pkg_security.create_user(p_username, p_password, p_full_name, p_role, p_district_code); END;
  PROCEDURE set_status (p_username VARCHAR2, p_status VARCHAR2) IS
  BEGIN urugo.pkg_security.set_status(p_username, p_status); END;
  PROCEDURE reset_password (p_username VARCHAR2, p_new_password VARCHAR2) IS
  BEGIN urugo.pkg_security.reset_password(p_username, p_new_password); END;
  PROCEDURE delete_user (p_username VARCHAR2) IS
  BEGIN urugo.pkg_security.delete_user(p_username); END;

  FUNCTION district_need RETURN SYS_REFCURSOR IS
  BEGIN RETURN urugo.pkg_reports.district_need; END;
  FUNCTION scenarios RETURN SYS_REFCURSOR IS
  BEGIN RETURN urugo.pkg_reports.scenarios; END;
  FUNCTION scenario_allocation (p_scenario_id NUMBER) RETURN SYS_REFCURSOR IS
  BEGIN RETURN urugo.pkg_reports.scenario_allocation(p_scenario_id); END;
  FUNCTION compare_scenarios (p_scenario_1 NUMBER, p_scenario_2 NUMBER,
                              p_scenario_3 NUMBER DEFAULT NULL) RETURN SYS_REFCURSOR IS
  BEGIN RETURN urugo.pkg_reports.compare_scenarios(p_scenario_1, p_scenario_2, p_scenario_3); END;
  FUNCTION mutuelle (p_q1 NUMBER DEFAULT NULL, p_q2 NUMBER DEFAULT NULL,
                     p_q3 NUMBER DEFAULT NULL, p_q4 NUMBER DEFAULT NULL,
                     p_q5 NUMBER DEFAULT NULL, p_max_subsidy NUMBER DEFAULT NULL) RETURN SYS_REFCURSOR IS
  BEGIN RETURN urugo.pkg_reports.mutuelle(p_q1, p_q2, p_q3, p_q4, p_q5, p_max_subsidy); END;
  FUNCTION connections (p_budget NUMBER, p_service VARCHAR2 DEFAULT 'BOTH') RETURN SYS_REFCURSOR IS
  BEGIN RETURN urugo.pkg_reports.connections(p_budget, p_service); END;
  FUNCTION support_by_quintile RETURN SYS_REFCURSOR IS
  BEGIN RETURN urugo.pkg_reports.support_by_quintile; END;
  FUNCTION support_vs_need RETURN SYS_REFCURSOR IS
  BEGIN RETURN urugo.pkg_reports.support_vs_need; END;
  FUNCTION forecast_accuracy RETURN SYS_REFCURSOR IS
  BEGIN RETURN urugo.pkg_reports.forecast_accuracy; END;
  FUNCTION district_forecast RETURN SYS_REFCURSOR IS
  BEGIN RETURN urugo.pkg_reports.district_forecast; END;
  FUNCTION alerts RETURN SYS_REFCURSOR IS
  BEGIN RETURN urugo.pkg_reports.alerts; END;
  FUNCTION load_report RETURN SYS_REFCURSOR IS
  BEGIN RETURN urugo.pkg_reports.load_report; END;
  FUNCTION rejected_summary (p_run_id NUMBER DEFAULT NULL) RETURN SYS_REFCURSOR IS
  BEGIN RETURN urugo.pkg_reports.rejected_summary(p_run_id); END;
  FUNCTION audit_log (p_rows NUMBER DEFAULT 30) RETURN SYS_REFCURSOR IS
  BEGIN RETURN urugo.pkg_reports.audit_log(p_rows); END;
  FUNCTION users RETURN SYS_REFCURSOR IS
  BEGIN RETURN urugo.pkg_reports.users; END;

  FUNCTION ask (p_question VARCHAR2) RETURN CLOB IS
  BEGIN RETURN pkg_ask.ask(p_question); END;
  PROCEDURE warm_up IS
  BEGIN pkg_ask.warm_up; END;
  FUNCTION ai_questions (p_rows NUMBER DEFAULT 20) RETURN SYS_REFCURSOR IS
  BEGIN RETURN urugo.pkg_reports.ai_questions(p_rows); END;

  PROCEDURE pipeline_run_now IS
  BEGIN urugo.pkg_pipeline.run_now; END;

  PROCEDURE auto_load_on (p_every_minutes NUMBER DEFAULT 10) IS
  BEGIN urugo.pkg_pipeline.schedule(p_every_minutes); END;

  PROCEDURE auto_load_off IS
  BEGIN urugo.pkg_pipeline.unschedule; END;

  FUNCTION pipeline_status RETURN SYS_REFCURSOR IS
  BEGIN RETURN urugo.pkg_pipeline.status; END;

  FUNCTION my_questions (p_rows NUMBER DEFAULT 10) RETURN SYS_REFCURSOR IS
  BEGIN RETURN urugo.pkg_reports.my_questions(p_rows); END;

  FUNCTION error_text (p_sqlerrm VARCHAR2) RETURN VARCHAR2 IS
  BEGIN
    RETURN REGEXP_REPLACE(REGEXP_SUBSTR(p_sqlerrm, '[^' || CHR(10) || ']+'), '^ORA-[0-9]{5}: ', '');
  END error_text;

END pkg_uhis_api;
/
SHOW ERRORS PACKAGE BODY pkg_uhis_api
