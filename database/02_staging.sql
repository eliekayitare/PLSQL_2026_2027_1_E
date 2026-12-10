
-- raw staging table
create table stg_grid3_roads (
    stage_id number generated always as identity primary key,
    source_feature_id varchar2(100),
    road_name varchar2(500),
    road_class varchar2(100),
    surface_type varchar2(100),
    length_km varchar2(50),
    speed_kph varchar2(50),
    source_id varchar2(100),
    iso3 varchar2(10),
    geometry_valid varchar2(5),
    loaded_at timestamp default systimestamp
);

-- rejected records table
create table rejected_grid3_roads (
    rejection_id number generated always as identity primary key,
    stage_id number not null,
    source_feature_id varchar2(100),
    road_name varchar2(500),
    road_class varchar2(100),
    surface_type varchar2(100),
    length_km varchar2(50),
    speed_kph varchar2(50),
    source_id varchar2(100),
    iso3 varchar2(10),
    rejection_reason varchar2(1000) not null,
    rejected_at timestamp default systimestamp,
    constraint uq_rejected_stage unique (stage_id)
);

-- Verify the imported records
select count(*) as total_staged
from stg_grid3_roads;

-- Inspect sample records
select *
from stg_grid3_roads
fetch first 10 rows only;

-- Checking missing values
select
    count(*) as total_records,
    sum(case when source_feature_id is null then 1 else 0 end)
        as missing_ids,
    sum(case when length_km is null then 1 else 0 end)
        as missing_lengths,
    sum(case when speed_kph is null then 1 else 0 end)
        as missing_speeds
from stg_grid3_roads;
