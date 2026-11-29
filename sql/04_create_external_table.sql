-- ==========================================================
-- step 9: create external table
-- why: to read the 262,000+ rows from the csv file 
-- directly from the hard drive without loading them yet
-- ==========================================================
create table ext_air_quality (
    reading_time varchar2(50),
    pm2_5 varchar2(50),
    us_aqi varchar2(50),
    city_name varchar2(50)
)
organization external (
    type oracle_loader
    default directory data_dir
    access parameters (
        records delimited by newline
        fields terminated by ','
        missing field values are null
    )
    location ('master_air_quality.csv')
)
reject limit unlimited;


create or replace directory data_dir as 'C:\oracle_data';

select * from ext_air_quality fetch first 5 rows only;