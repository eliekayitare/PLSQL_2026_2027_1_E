-- ==========================================================
-- step 20: flexible pl/sql functions for the frontend
-- ==========================================================
set serveroutput on;

-- question 1: highest pm2.5 for a specific month and year
create or replace function get_highest_pm25(
    p_month in number,
    p_year in number
) return varchar2 as
    v_city varchar2(100);
begin
    select c.city_name into v_city
    from air_quality_readings a
    join cities c on a.city_id = c.city_id
    where extract(month from a.reading_time) = p_month
      and extract(year from a.reading_time) = p_year
    group by c.city_name
    order by avg(a.pm2_5) desc
    fetch first 1 rows only;

    return v_city;
exception
    when no_data_found then
        return 'no data available for that month and year';
end;
/

-- question 2: count health alerts for a specific city
create or replace function get_alert_count(
    p_city_name in varchar2
) return number as
    v_count number;
begin
    select count(*) into v_count
    from alerts a
    join cities c on a.city_id = c.city_id
    where lower(c.city_name) = lower(p_city_name)
      and a.alert_time >= sysdate - 30;

    return v_count;
end;
/

-- question 4: worst hour for a specific city
create or replace function get_worst_hour(
    p_city_name in varchar2
) return varchar2 as
    v_hour varchar2(10);
begin
    select to_char(a.reading_time, 'HH24') into v_hour
    from air_quality_readings a
    join cities c on a.city_id = c.city_id
    where lower(c.city_name) = lower(p_city_name)
    group by to_char(a.reading_time, 'HH24')
    order by avg(a.us_aqi) desc
    fetch first 1 rows only;

    return v_hour || ':00';
exception
    when no_data_found then
        return 'no data';
end;
/