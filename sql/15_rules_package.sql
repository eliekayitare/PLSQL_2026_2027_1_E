-- ==========================================================
-- step 21: central rules package
-- why: to allow the instructor to change business rules 
-- easily during the live demo (like the example video)
-- ==========================================================
create or replace package rules_pkg as
    -- rule 1: pm2.5 threshold for warning alerts (currently 75)
    c_pm25_warning_threshold constant number := 75;
    
    -- rule 2: aqi threshold for emergency alerts (currently 200)
    c_aqi_emergency_threshold constant number := 200;
    
    -- rule 3: predicted aqi threshold for proactive alerts (currently 150)
    c_predictive_threshold constant number := 150;
end rules_pkg;
/