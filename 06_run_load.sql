-- Initial pipeline execution (run as EQ_APP)
SET SERVEROUTPUT ON SIZE UNLIMITED

-- 1. Extract CSV into eq_raw
VARIABLE v_load NUMBER
EXEC :v_load := pkg_etl.extract_file('earthquakes_all.csv');
PRINT v_load

-- 2. Profile raw data using 05_profile_raw.sql with :v_load, add any region aliases, then COMMIT.

-- 3. Transform and load
EXEC pkg_etl.transform_load(:v_load);

-- 4. Print summary report
EXEC pkg_etl.print_report(:v_load);

-- Post-load verification
SELECT COUNT(*) FROM earthquakes;
SELECT * FROM eq_rejects WHERE load_id = :v_load FETCH FIRST 20 ROWS ONLY;

-- List yearly partitions
SELECT partition_name, high_value FROM user_tab_partitions
WHERE  table_name = 'EARTHQUAKES' ORDER BY partition_position;

-- Refresh table statistics
EXEC DBMS_STATS.GATHER_TABLE_STATS(USER, 'EARTHQUAKES');

-- Incremental load example:
-- EXEC pkg_etl.run_full_load('eq_2026_01.csv');
-- Existing events are rejected as DB_RULE (duplicate key).
