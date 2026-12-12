SET ECHO OFF
SET VERIFY OFF
SET DEFINE ON
ACCEPT web_password CHAR HIDE PROMPT 'Set a random LAND_WEB_APP database password (max 30 chars): '

ALTER SESSION SET CONTAINER=XEPDB1;
CREATE USER land_web_app IDENTIFIED BY "&web_password" ACCOUNT UNLOCK;
GRANT CREATE SESSION TO land_web_app;

CREATE OR REPLACE SYNONYM land_web_app.web_auth_pkg FOR lecturer.web_auth_pkg;
CREATE OR REPLACE SYNONYM land_web_app.registration_pkg FOR lecturer.registration_pkg;
CREATE OR REPLACE SYNONYM land_web_app.land_utils_pkg FOR lecturer.land_utils_pkg;
CREATE OR REPLACE SYNONYM land_web_app.vw_ai_registration_gap_by_district FOR lecturer.vw_ai_registration_gap_by_district;
CREATE OR REPLACE SYNONYM land_web_app.vw_ai_application_status FOR lecturer.vw_ai_application_status;
CREATE OR REPLACE SYNONYM land_web_app.vw_ai_right_type_gap FOR lecturer.vw_ai_right_type_gap;
CREATE OR REPLACE SYNONYM land_web_app.vw_ai_dispute_pressure FOR lecturer.vw_ai_dispute_pressure;
CREATE OR REPLACE SYNONYM land_web_app.vw_ai_prediction FOR lecturer.vw_ai_prediction;
CREATE OR REPLACE SYNONYM land_web_app.vw_web_parcels FOR lecturer.vw_web_parcels;
CREATE OR REPLACE SYNONYM land_web_app.vw_web_my_applications FOR lecturer.vw_web_my_applications;
CREATE OR REPLACE SYNONYM land_web_app.vw_web_officer_queue FOR lecturer.vw_web_officer_queue;
CREATE OR REPLACE SYNONYM land_web_app.vw_web_awareness FOR lecturer.vw_web_awareness;
CREATE OR REPLACE SYNONYM land_web_app.vw_web_open_disputes FOR lecturer.vw_web_open_disputes;
CREATE OR REPLACE SYNONYM land_web_app.vw_web_users FOR lecturer.vw_web_users;
CREATE OR REPLACE SYNONYM land_web_app.vw_web_system_parameters FOR lecturer.vw_web_system_parameters;
CREATE OR REPLACE SYNONYM land_web_app.vw_web_districts FOR lecturer.vw_web_districts;

UNDEFINE web_password
SET DEFINE OFF
