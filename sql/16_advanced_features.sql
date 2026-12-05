-- 1. Fix Q1 (All cities, no 12-month limit)
create or replace view v_q1_avg_pm25_by_city as
select c.city_name, round(avg(a.pm2_5), 2) as avg_pm25
from air_quality_readings a join cities c on a.city_id = c.city_id
group by c.city_name order by avg_pm25 desc;

-- 2. Fix Q3 (Winter vs Summer - now grouped by city as well)
create or replace view v_q3_seasonal_trend as
select 
    c.city_name,
    case when to_char(a.reading_time, 'MM') in ('12', '01', '02') then 'winter'
         when to_char(a.reading_time, 'MM') in ('06', '07', '08') then 'summer'
    end as season,
    round(avg(a.us_aqi), 2) as avg_aqi
from air_quality_readings a join cities c on a.city_id = c.city_id
where to_char(a.reading_time, 'MM') in ('12', '01', '02', '06', '07', '08')
group by c.city_name, case when to_char(a.reading_time, 'MM') in ('12', '01', '02') then 'winter'
         when to_char(a.reading_time, 'MM') in ('06', '07', '08') then 'summer' end;

-- 3. NEW CHART: Pie Chart (AQI Categories Distribution)
create or replace view v_q4_aqi_distribution as
select 
    case when us_aqi <= 50 then 'Good'
         when us_aqi <= 100 then 'Moderate'
         when us_aqi <= 150 then 'Unhealthy for Sensitive'
         when us_aqi <= 200 then 'Unhealthy'
         else 'Hazardous' end as category,
    count(*) as total_readings
from air_quality_readings
group by case when us_aqi <= 50 then 'Good'
              when us_aqi <= 100 then 'Moderate'
              when us_aqi <= 150 then 'Unhealthy for Sensitive'
              when us_aqi <= 200 then 'Unhealthy'
              else 'Hazardous' end;

-- 4. NEW CHART: Line Chart (Monthly AQI Trend for a specific city)
create or replace view v_q5_monthly_trend as
select 
    c.city_name,
    to_char(a.reading_time, 'YYYY-MM') as month,
    round(avg(a.us_aqi), 2) as avg_aqi
from air_quality_readings a join cities c on a.city_id = c.city_id
group by c.city_name, to_char(a.reading_time, 'YYYY-MM')
order by month;

-- 5. NEW CHART: Scatter/Bar (Worst hour of the day)
create or replace view v_q6_worst_hours as
select 
    c.city_name,
    to_char(a.reading_time, 'HH24') as hour_of_day,
    round(avg(a.us_aqi), 2) as avg_aqi
from air_quality_readings a join cities c on a.city_id = c.city_id
group by c.city_name, to_char(a.reading_time, 'HH24');