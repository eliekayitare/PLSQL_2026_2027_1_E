-- ==========================================================
-- step 11: bulk load from staging to main table
-- why: assignment requires bulk collect and forall. 
-- this is much faster than inserting row by row.
-- ==========================================================
set serveroutput on;

declare
    -- define a type that matches the staging table structure
    type t_staging_array is table of staging_air_quality%rowtype;
    
    -- declare a variable to hold the data in memory
    v_staging_data t_staging_array;
    
    v_inserted_count number := 0;
begin
    -- 1. bulk collect the data into memory
    select * 
    bulk collect into v_staging_data
    from staging_air_quality
    where city_name is not null;

    -- 2. if we have data, use forall to insert it into the main table
    if v_staging_data.count > 0 then
        
        -- we must handle the date conversion here because the 
        -- staging table has text, but the main table needs a timestamp
        forall i in 1..v_staging_data.count
            insert into air_quality_readings (
                city_id, 
                reading_time, 
                pm2_5, 
                us_aqi
            ) values (
                -- we use a subquery to find the city_id based on the name
                (select city_id from cities where city_name = v_staging_data(i).city_name),
                -- convert the text timestamp to a real oracle timestamp
                to_timestamp(v_staging_data(i).reading_time, 'YYYY-MM-DD"T"HH24:MI'),
                v_staging_data(i).pm2_5,
                v_staging_data(i).us_aqi
            );
            
        v_inserted_count := v_staging_data.count;
        commit;
        
        dbms_output.put_line('--- bulk load report ---');
        dbms_output.put_line('successfully inserted into main table: ' || v_inserted_count || ' rows');
    else
        dbms_output.put_line('no data found in staging table.');
    end if;

exception
    when others then
        dbms_output.put_line('error during bulk load: ' || sqlerrm);
        rollback;
end;
/