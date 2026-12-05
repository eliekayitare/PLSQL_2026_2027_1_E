-- ==========================================================
-- step 17: trigger 3 - proactive predictive alert (innovation 9)
-- ==========================================================
create or replace trigger trg_proactive_prediction
after insert on predictions
for each row
declare
    v_city_name varchar2(100);
begin
    select city_name into v_city_name from cities where city_id = :new.city_id;

    -- using the rules package for the threshold (currently 150)
    if :new.predicted_aqi > rules_pkg.c_predictive_threshold then
        insert into alerts (city_id, severity, message)
        values (
            :new.city_id, 
            'predictive_warning', 
            'proactive alert: predicted aqi for ' || v_city_name || ' tomorrow is ' || round(:new.predicted_aqi, 2) || '. prepare now!'
        );
    end if;
end;
/