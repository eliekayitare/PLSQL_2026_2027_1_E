-- ===========================================
-- SCRIPT  : 16_ai_readonly.sql
-- Phase   : 8 - read-only access for charts and the AI assistant
-- Account : bikeflow_ai (created by SYSTEM: CREATE SESSION only)
--           CREATE USER bikeflow_ai IDENTIFIED BY BikeFlowAI2026;
--           GRANT CREATE SESSION TO bikeflow_ai;
-- Author  : Kavumbagu Nicolas | ID: 28289
-- ===========================================
SET SERVEROUTPUT ON

-- forecast of the winning method only (so the AI never adds both methods together)
CREATE OR REPLACE VIEW v_ai_forecast AS
SELECT f.station_id,
       f.station_name,
       f.capacity,
       f.target_date,
       f.predicted_rides
FROM   v_forecast_next_week f
WHERE  f.method = (SELECT method
                   FROM   predictions
                   WHERE  actual_rides IS NOT NULL
                   GROUP  BY method
                   ORDER  BY AVG(ABS(predicted_rides - actual_rides))
                   FETCH FIRST 1 ROW ONLY);

-- layer 1: SELECT on views only - no table, no personal data (APP_USERS, RENTALS)
GRANT SELECT ON v_q1_busiest_stations      TO bikeflow_ai;
GRANT SELECT ON v_q2_peak_hours            TO bikeflow_ai;
GRANT SELECT ON v_q3_member_vs_casual      TO bikeflow_ai;
GRANT SELECT ON v_q4_stations_running_low  TO bikeflow_ai;
GRANT SELECT ON v_q5_duration_by_bike_type TO bikeflow_ai;
GRANT SELECT ON v_daily_rides              TO bikeflow_ai;
GRANT SELECT ON v_station_daily_flow       TO bikeflow_ai;
GRANT SELECT ON v_ai_forecast              TO bikeflow_ai;
GRANT SELECT ON v_prediction_vs_actual     TO bikeflow_ai;

-- proof: what bikeflow_ai is allowed to do
SELECT grantee, table_name, privilege
FROM   user_tab_privs
WHERE  grantee = 'BIKEFLOW_AI'
ORDER  BY table_name;