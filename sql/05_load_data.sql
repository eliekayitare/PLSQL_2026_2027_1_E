-- ==========================================================
-- step 10: pl/sql procedure to clean and load data
-- why: to move data from external table to staging and reject bad rows
-- ==========================================================
set serveroutput on;

create or replace procedure load_air_quality_data as
    -- declare variables to hold the count of loaded and rejected rows
    v_loaded_count number := 0;
    v_rejected_count number := 0;
    
    -- declare custom exceptions for our business rules
    e_header_row exception;
    e_missing_data exception;
    e_negative_data exception;

begin
    -- first, clear the staging and rejected tables so we can run this multiple times
    execute immediate 'truncate table staging_air_quality';
    execute immediate 'truncate table rejected_records';

    dbms_output.put_line('starting data load...');

    -- use a cursor to loop through the external table
    for rec in (select * from ext_air_quality) loop
        begin
            -- rule 1: reject header rows
            -- if the time column says 'time' or 'reading_time', it's a header
            if rec.reading_time = 'time' then
                raise e_header_row;
            end if;

            -- rule 2: reject missing data (nulls or 'nan')
            if rec.pm2_5 is null or lower(trim(rec.pm2_5)) = 'nan' or 
               rec.us_aqi is null or lower(trim(rec.us_aqi)) = 'nan' then
                raise e_missing_data;
            end if;

            -- rule 3: reject negative numbers (business rule from proposal)
            if to_number(rec.pm2_5) < 0 or to_number(rec.us_aqi) < 0 then
                raise e_negative_data;
            end if;

            -- if we pass all checks, insert into staging table
            insert into staging_air_quality (
                city_name, reading_time, pm2_5, us_aqi
            ) values (
                rec.city_name, rec.reading_time, to_number(rec.pm2_5), to_number(rec.us_aqi)
            );
            
            v_loaded_count := v_loaded_count + 1;

        exception
            -- if a rule is broken, reject the row and log the reason
            when e_header_row then
                insert into rejected_records (city_name, reading_time, raw_pm2_5, raw_us_aqi, rejection_reason)
                values (rec.city_name, rec.reading_time, rec.pm2_5, rec.us_aqi, 'header row detected');
                v_rejected_count := v_rejected_count + 1;
                
            when e_missing_data then
                insert into rejected_records (city_name, reading_time, raw_pm2_5, raw_us_aqi, rejection_reason)
                values (rec.city_name, rec.reading_time, rec.pm2_5, rec.us_aqi, 'missing data (nan or null)');
                v_rejected_count := v_rejected_count + 1;
                
            when e_negative_data then
                insert into rejected_records (city_name, reading_time, raw_pm2_5, raw_us_aqi, rejection_reason)
                values (rec.city_name, rec.reading_time, rec.pm2_5, rec.us_aqi, 'negative value detected');
                v_rejected_count := v_rejected_count + 1;
                
            when others then
                -- catch formatting errors (e.g., if there is a random letter in the number)
                insert into rejected_records (city_name, reading_time, raw_pm2_5, raw_us_aqi, rejection_reason)
                values (rec.city_name, rec.reading_time, rec.pm2_5, rec.us_aqi, 'invalid format');
                v_rejected_count := v_rejected_count + 1;
        end;
    end loop;

    -- commit the changes
    commit;
    
    -- print the final report for the user
    dbms_output.put_line('--- load report ---');
    dbms_output.put_line('successfully loaded: ' || v_loaded_count || ' rows');
    dbms_output.put_line('rejected: ' || v_rejected_count || ' rows');
end;
/


-- turn on the output so we can see the report
set serveroutput on;

-- execute the procedure we just created
begin
    load_air_quality_data;
end;
/