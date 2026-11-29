-- ==========================================================
-- step 16: what-if simulator (innovation 3)
-- why: to allow officers to see the impact of a pollution spike
-- without changing real data
-- ==========================================================
set serveroutput on;

create or replace procedure simulate_pollution_spike(
    p_city_name in varchar2,
    p_increase_pct in number
) as
    v_city_id number;
    v_current_avg_aqi number;
    v_simulated_aqi number;
    v_new_alerts number := 0;
    v_alert_threshold number := 75; -- our rule: pm2.5 > 75 triggers an alert
begin
    -- check if the user is active (using our security package)
    security_pkg.check_user_status('officer1');
    security_pkg.check_user_role('officer1', 'environmental_officer');

    -- get the city id
    select city_id into v_city_id from cities where lower(city_name) = lower(p_city_name);

    -- calculate the current average aqi for that city
    select avg(us_aqi) into v_current_avg_aqi
    from air_quality_readings
    where city_id = v_city_id;

    -- if there is no data, exit
    if v_current_avg_aqi is null then
        dbms_output.put_line('no data available for ' || p_city_name);
        return;
    end if;

    -- apply the percentage increase (the "what-if" part)
    v_simulated_aqi := v_current_avg_aqi * (1 + (p_increase_pct / 100));

    -- count how many readings would trigger the alert if this happened
    select count(*) into v_new_alerts
    from air_quality_readings
    where city_id = v_city_id
      and (us_aqi * (1 + (p_increase_pct / 100))) > v_alert_threshold;

    -- print the results to the user
    dbms_output.put_line('--- what-if simulation for ' || upper(p_city_name) || ' ---');
    dbms_output.put_line('current average aqi: ' || round(v_current_avg_aqi, 2));
    dbms_output.put_line('scenario: ' || p_increase_pct || '% increase in pollution');
    dbms_output.put_line('simulated average aqi: ' || round(v_simulated_aqi, 2));
    dbms_output.put_line('estimated new health alerts: ' || v_new_alerts || ' rows');

exception
    when no_data_found then
        dbms_output.put_line('error: city ' || p_city_name || ' not found.');
    when others then
        dbms_output.put_line('error: ' || sqlerrm);
end;
/


begin
    simulate_pollution_spike('beijing', 30);
end;
/