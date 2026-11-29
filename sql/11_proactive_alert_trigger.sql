-- ==========================================================
-- step 17: trigger 3 - proactive predictive alert (innovation 9)
-- why: to warn citizens today if tomorrow's prediction is bad
-- ==========================================================
create or replace trigger trg_proactive_prediction
after insert on predictions
for each row
declare
    v_city_name varchar2(100);
begin
    -- get the city name for the alert message
    select city_name into v_city_name from cities where city_id = :new.city_id;

    -- if the predicted aqi is greater than 150 (unhealthy), trigger an alert
    if :new.predicted_aqi > 150 then
        insert into alerts (city_id, severity, message)
        values (
            :new.city_id, 
            'predictive_warning', 
            'proactive alert: predicted aqi for ' || v_city_name || ' tomorrow is ' || round(:new.predicted_aqi, 2) || '. prepare now!'
        );
    end if;
end;
/




-- insert the prediction from our python model
insert into predictions (city_id, prediction_date, predicted_aqi, model_used)
values (1, sysdate + 1, 163.42, 'linear regression');

commit;

-- check the alerts table to see if the trigger fired
select alert_id, city_id, severity, message 
from alerts 
where severity = 'predictive_warning';