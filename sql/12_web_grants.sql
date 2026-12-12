WHENEVER SQLERROR EXIT SQL.SQLCODE ROLLBACK

GRANT EXECUTE ON web_auth_pkg TO land_web_app;
GRANT EXECUTE ON registration_pkg TO land_web_app;
GRANT EXECUTE ON land_utils_pkg TO land_web_app;
GRANT SELECT ON vw_ai_registration_gap_by_district TO land_web_app;
GRANT SELECT ON vw_ai_application_status TO land_web_app;
GRANT SELECT ON vw_ai_right_type_gap TO land_web_app;
GRANT SELECT ON vw_ai_dispute_pressure TO land_web_app;
GRANT SELECT ON vw_ai_prediction TO land_web_app;
GRANT SELECT ON vw_web_parcels TO land_web_app;
GRANT SELECT ON vw_web_my_applications TO land_web_app;
GRANT SELECT ON vw_web_officer_queue TO land_web_app;
GRANT SELECT ON vw_web_awareness TO land_web_app;
GRANT SELECT ON vw_web_open_disputes TO land_web_app;
GRANT SELECT ON vw_web_users TO land_web_app;
GRANT SELECT ON vw_web_system_parameters TO land_web_app;
GRANT SELECT ON vw_web_districts TO land_web_app;
GRANT SELECT ON vw_web_eda_overview TO land_web_app;
