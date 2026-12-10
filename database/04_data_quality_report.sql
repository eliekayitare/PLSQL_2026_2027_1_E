-- Total staging records
select count(*) as total_staged
from stg_grid3_roads;

-- Successfully loaded records
select count(*) as total_loaded
from road_segments
where source_feature_id in (
    select source_feature_id
    from stg_grid3_roads
);

-- Rejected records
select count(*) as total_rejected
from rejected_grid3_roads;

-- Rejection reason
select
    rejection_reason,
    count(*) as rejected_count
from rejected_grid3_roads
group by rejection_reason
order by rejected_count desc;

-- Check whether any records were duplicated
select
    source_feature_id,
    count(*) as occurrences
from stg_grid3_roads
where source_feature_id is not null
group by source_feature_id
having count(*) > 1;

-- Inspect accepted geographical records
select
    source_feature_id,
    road_name,
    road_class,
    surface_type,
    length_km,
    speed_kph
from road_segments
fetch first 20 rows only;

-- Calculate the total road length
select
    count(*) as road_count,
    round(sum(length_km), 2) as total_length_km,
    round(avg(length_km), 2) as average_length_km,
    round(avg(speed_kph), 2) as average_speed_kph
from road_segments;