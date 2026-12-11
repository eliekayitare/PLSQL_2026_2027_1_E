SET SERVEROUTPUT ON SIZE UNLIMITED
SET FEEDBACK OFF
SET LINESIZE 200
SET PAGESIZE 100

PROMPT ===== Every table and its number of rows =====
DECLARE
    v_rows NUMBER;
BEGIN
    FOR t IN (SELECT table_name FROM user_tables
              WHERE external = 'NO' ORDER BY table_name) LOOP
        EXECUTE IMMEDIATE 'SELECT COUNT(*) FROM "' || t.table_name || '"' INTO v_rows;
        DBMS_OUTPUT.PUT_LINE(RPAD(t.table_name, 30) || LPAD(TO_CHAR(v_rows, '999,990'), 10));
    END LOOP;
END;
/

PROMPT ===== Cleaned readings (first 10 of the real file) =====
SELECT src_row_no, minute_no, temperature_c, humidity_pct, mq135, class_id, tvc_lab, quality_flag
FROM   sensor_readings
WHERE  load_run_id = (SELECT MAX(load_run_id) FROM load_runs
                      WHERE status = 'DONE' AND file_name NOT LIKE 'TEST%')
ORDER  BY src_row_no
FETCH  FIRST 10 ROWS ONLY;

PROMPT ===== Rejected rows by reason =====
SELECT reason_code, COUNT(*) AS rows_rejected
FROM   load_rejects
WHERE  load_run_id = (SELECT MAX(load_run_id) FROM load_runs
                      WHERE status = 'DONE' AND file_name NOT LIKE 'TEST%')
GROUP  BY reason_code
ORDER  BY reason_code;
