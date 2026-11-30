-- ==========================================================
-- step 18: create read-only views for the ai
-- why: the assignment requires the ai to only read from views
-- and never modify the real tables.
-- ==========================================================

-- view 1: gives the ai a clear, clean look at city averages
create or replace view v_city_averages as
select 
    c.city_name,
    round(avg(a.pm2_5), 2) as average_pm2_5,
    round(avg(a.us_aqi), 2) as average_aqi,
    count(*) as total_readings
from cities c
join air_quality_readings a on c.city_id = a.city_id
group by c.city_name;

-- view 2: gives the ai a view of the worst hours of the day
create or replace view v_worst_hours as
select 
    c.city_name,
    to_char(a.reading_time, 'HH24') as hour_of_day,
    round(avg(a.us_aqi), 2) as average_aqi
from cities c
join air_quality_readings a on c.city_id = a.city_id
group by c.city_name, to_char(a.reading_time, 'HH24');

-- view 3: gives the ai a view of the current active alerts
create or replace view v_active_alerts as
select 
    a.alert_id,
    c.city_name,
    a.severity,
    a.message,
    a.alert_time
from alerts a
join cities c on a.city_id = c.city_id
where a.status = 'active';