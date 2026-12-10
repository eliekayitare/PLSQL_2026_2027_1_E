set serveroutput on;

create or replace force view vw_grid3_quality as
with ranked as (
    select
        s.*,
        row_number() over (
            partition by source_feature_id
            order by stage_id
        ) as duplicate_no
    from stg_grid3_roads s
),

checked as (
    select
        r.*,

        case
            when length_km is null then 0
            when validate_conversion(
                trim(length_km) as number,
                '999999999999999D999999999999',
                'NLS_NUMERIC_CHARACTERS=''.,'''
            ) = 0 then 0
            when to_number(
                trim(length_km),
                '999999999999999D999999999999',
                'NLS_NUMERIC_CHARACTERS=''.,'''
            ) <= 0 then 0
            else 1
        end as length_valid,

        case
            when speed_kph is null then 1
            when validate_conversion(
                trim(speed_kph) as number,
                '999999999999999D999999999999',
                'NLS_NUMERIC_CHARACTERS=''.,'''
            ) = 0 then 0
            when to_number(
                trim(speed_kph),
                '999999999999999D999999999999',
                'NLS_NUMERIC_CHARACTERS=''.,'''
            ) <= 0 then 0
            else 1
        end as speed_valid

    from ranked r
)

select
    stage_id,
    source_feature_id,
    road_name,
    road_class,
    surface_type,
    length_km,
    speed_kph,
    source_id,
    iso3,
    geometry_valid,
    loaded_at,
    duplicate_no,

    trim(both ';' from
        case
            when source_feature_id is null
            then 'missing road identifier;' else ''
        end ||

        case
            when geometry_valid <> '1'
                 or geometry_valid is null
            then 'invalid geometry;' else ''
        end ||

        case
            when length_valid = 0
            then 'invalid road length;' else ''
        end ||

        case
            when speed_valid = 0
            then 'invalid speed;' else ''
        end ||

        case
            when duplicate_no > 1
            then 'duplicate source identifier;' else ''
        end ||

        case
            when exists (
                select 1
                from road_segments rs
                where rs.source_feature_id =
                      checked.source_feature_id
            )
            then 'identifier already loaded;' else ''
        end
    ) as rejection_reason

from checked;

-- Created a rejected and valid records
declare
    v_rejected number := 0;
    v_loaded number := 0;

begin
    -- preserve rejected records
    insert into rejected_grid3_roads (
        stage_id,
        source_feature_id,
        road_name,
        road_class,
        surface_type,
        length_km,
        speed_kph,
        source_id,
        iso3,
        rejection_reason
    )
    select
        stage_id,
        source_feature_id,
        road_name,
        road_class,
        surface_type,
        length_km,
        speed_kph,
        source_id,
        iso3,
        rejection_reason
    from vw_grid3_quality q
    where rejection_reason is not null
      and not exists (
          select 1
          from rejected_grid3_roads x
          where x.stage_id = q.stage_id
      );

    v_rejected := sql%rowcount;

    -- load valid records
    insert into road_segments (
        source_feature_id,
        road_name,
        road_class,
        surface_type,
        length_km,
        speed_kph
    )
    select
        source_feature_id,
        road_name,
        road_class,
        surface_type,

        to_number(
            trim(length_km),
            '999999999999999D999999999999',
            'NLS_NUMERIC_CHARACTERS=''.,'''
        ),

        case
            when speed_kph is not null then
                to_number(
                    trim(speed_kph),
                    '999999999999999D999999999999',
                    'NLS_NUMERIC_CHARACTERS=''.,'''
                )
            else null
        end

    from vw_grid3_quality q

    where rejection_reason is null

      and validate_conversion(
          trim(length_km) as number,
          '999999999999999D999999999999',
          'NLS_NUMERIC_CHARACTERS=''.,'''
      ) = 1

      and (
          speed_kph is null
          or validate_conversion(
              trim(speed_kph) as number,
              '999999999999999D999999999999',
              'NLS_NUMERIC_CHARACTERS=''.,'''
          ) = 1
      )

      and not exists (
          select 1
          from road_segments r
          where r.source_feature_id = q.source_feature_id
      );

    v_loaded := sql%rowcount;

    dbms_output.put_line(
        'rejected records: ' || v_rejected
    );

    dbms_output.put_line(
        'valid records loaded: ' || v_loaded
    );

    commit;

exception
    when others then
        rollback;

        dbms_output.put_line(
            'data cleaning failed: ' || sqlerrm
        );

        raise;
end;
/



-- verify the view created
select stage_id, length_km, speed_kph, rejection_reason
from vw_grid3_quality
order by stage_id;

-- check rejected record
select rejection_reason, count(*) as total
from vw_grid3_quality
where rejection_reason is not null
group by rejection_reason;

-- check valid records
select count(*) as valid_records
from vw_grid3_quality
where rejection_reason is null;

