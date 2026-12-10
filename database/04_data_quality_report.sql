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

