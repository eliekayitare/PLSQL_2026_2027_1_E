CREATE OR REPLACE PACKAGE BODY pkg_load AS

    CURSOR c_stg (p_run_id NUMBER) IS
        SELECT s.*,
               ROW_NUMBER() OVER (PARTITION BY s.minute_no, s.temperature_c, s.humidity_pct,
                                               s.mq2, s.mq3, s.mq4, s.mq5,
                                               s.mq135, s.mq136, s.mq137, s.mq138
                                  ORDER BY s.stg_id) AS copy_no
        FROM   stg_beef_readings s
        WHERE  s.load_run_id = p_run_id
        ORDER  BY s.stg_id;

    TYPE t_stg_tab    IS TABLE OF c_stg%ROWTYPE;
    TYPE t_good_tab   IS TABLE OF sensor_readings%ROWTYPE INDEX BY PLS_INTEGER;
    TYPE t_reject_tab IS TABLE OF load_rejects%ROWTYPE INDEX BY PLS_INTEGER;

    g_run_id      NUMBER;
    g_session_id  NUMBER;
    g_test_run    VARCHAR2(1);
    g_prev        sensor_readings%ROWTYPE;
    g_seq         NUMBER;
    g_changes     VARCHAR2(400);
    g_read        NUMBER;
    g_loaded      NUMBER;
    g_rejected    NUMBER;
    g_zero        NUMBER;
    g_spike       NUMBER;


    PROCEDURE start_run (p_user_id IN NUMBER) IS
        v_running   NUMBER;
        v_file_name VARCHAR2(100);
    BEGIN
        SELECT COUNT(*) INTO v_running FROM load_runs WHERE status = 'RUNNING';
        IF v_running > 0 THEN
            RAISE_APPLICATION_ERROR(-20060, 'Another load is still RUNNING. Wait for it to finish.');
        END IF;

        IF g_test_run = 'Y' THEN
            v_file_name := 'TEST FILE ' || c_test_file;
        ELSE
            v_file_name := c_real_file;
        END IF;

        INSERT INTO load_runs (file_name, started_by)
        VALUES (v_file_name, p_user_id)
        RETURNING load_run_id INTO g_run_id;
        COMMIT;

        IF g_test_run = 'Y' THEN
            INSERT INTO stg_beef_readings (load_run_id, src_row_no, minute_no, temperature_c, humidity_pct,
                                           mq2, mq3, mq4, mq5, mq135, mq136, mq137, mq138, class_label, tvc)
            SELECT g_run_id, TRIM(src_row_no), TRIM(minute_no), TRIM(temperature_c), TRIM(humidity_pct),
                   TRIM(mq2), TRIM(mq3), TRIM(mq4), TRIM(mq5), TRIM(mq135), TRIM(mq136), TRIM(mq137),
                   TRIM(mq138), TRIM(class_label), TRIM(REPLACE(tvc, CHR(13), ''))
            FROM   stg_beef_test_ext;
        ELSE
            INSERT INTO stg_beef_readings (load_run_id, src_row_no, minute_no, temperature_c, humidity_pct,
                                           mq2, mq3, mq4, mq5, mq135, mq136, mq137, mq138, class_label, tvc)
            SELECT g_run_id, TRIM(src_row_no), TRIM(minute_no), TRIM(temperature_c), TRIM(humidity_pct),
                   TRIM(mq2), TRIM(mq3), TRIM(mq4), TRIM(mq5), TRIM(mq135), TRIM(mq136), TRIM(mq137),
                   TRIM(mq138), TRIM(class_label), TRIM(REPLACE(tvc, CHR(13), ''))
            FROM   stg_beef_ext;
        END IF;

        g_read := SQL%ROWCOUNT;
        COMMIT;
    END start_run;


    PROCEDURE prepare_reference IS
        v_batch_id  NUMBER;
        v_device_id NUMBER;
    BEGIN
        v_batch_id  := pkg_lookup.batch_id_of('REF-0001');
        v_device_id := pkg_lookup.device_id_of('ENOSE-REF-01');

        SELECT session_id INTO g_session_id
        FROM   monitoring_sessions
        WHERE  batch_id = v_batch_id;

        DELETE FROM tvc_predictions WHERE session_id = g_session_id;
        DELETE FROM sensor_readings WHERE session_id = g_session_id AND source = 'LOADED';
        UPDATE monitoring_sessions
        SET    status = 'OPEN', ended_at = NULL, reading_count = 0,
               first_minute_no = NULL, first_tvc_est = NULL,
               last_minute_no = NULL, last_tvc_est = NULL
        WHERE  session_id = g_session_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            INSERT INTO monitoring_sessions (batch_id, device_id)
            VALUES (v_batch_id, v_device_id)
            RETURNING session_id INTO g_session_id;
    END prepare_reference;


    PROCEDURE convert_row (p_stg IN c_stg%ROWTYPE, p_row IN OUT sensor_readings%ROWTYPE, o_ok OUT VARCHAR2) IS
    BEGIN
        p_row.src_row_no    := TO_NUMBER(p_stg.src_row_no);
        p_row.minute_no     := TO_NUMBER(p_stg.minute_no);
        p_row.temperature_c := TO_NUMBER(p_stg.temperature_c);
        p_row.humidity_pct  := TO_NUMBER(p_stg.humidity_pct);
        p_row.mq2           := TO_NUMBER(p_stg.mq2);
        p_row.mq3           := TO_NUMBER(p_stg.mq3);
        p_row.mq4           := TO_NUMBER(p_stg.mq4);
        p_row.mq5           := TO_NUMBER(p_stg.mq5);
        p_row.mq135         := TO_NUMBER(p_stg.mq135);
        p_row.mq136         := TO_NUMBER(p_stg.mq136);
        p_row.mq137         := TO_NUMBER(p_stg.mq137);
        p_row.mq138         := TO_NUMBER(p_stg.mq138);
        p_row.class_id      := TO_NUMBER(p_stg.class_label);
        p_row.tvc_lab       := TO_NUMBER(p_stg.tvc);
        o_ok := 'Y';
    EXCEPTION
        WHEN VALUE_ERROR OR INVALID_NUMBER THEN
            o_ok := 'N';
    END convert_row;


    FUNCTION check_row (p_stg IN c_stg%ROWTYPE, p_row IN OUT sensor_readings%ROWTYPE,
                        o_detail OUT VARCHAR2) RETURN VARCHAR2 IS
        v_ok VARCHAR2(1);
    BEGIN
        IF p_stg.src_row_no IS NULL OR p_stg.minute_no IS NULL OR p_stg.temperature_c IS NULL
           OR p_stg.humidity_pct IS NULL OR p_stg.mq2 IS NULL OR p_stg.mq3 IS NULL OR p_stg.mq4 IS NULL
           OR p_stg.mq5 IS NULL OR p_stg.mq135 IS NULL OR p_stg.mq136 IS NULL OR p_stg.mq137 IS NULL
           OR p_stg.mq138 IS NULL OR p_stg.class_label IS NULL OR p_stg.tvc IS NULL THEN
            o_detail := 'A required value is empty';
            RETURN 'MISSING_VALUE';
        END IF;

        convert_row(p_stg, p_row, v_ok);
        IF v_ok = 'N' THEN
            o_detail := 'A value is not a number';
            RETURN 'BAD_NUMBER';
        END IF;

        IF p_row.temperature_c = 0 AND p_row.humidity_pct = 0 THEN
            o_detail := 'Temperature 0 and humidity 0 together: the DHT11 sensor did not read';
            RETURN 'SENSOR_READ_FAIL';
        END IF;

        IF p_row.humidity_pct < pkg_rules.c_hum_min OR p_row.humidity_pct > pkg_rules.c_hum_max
           OR p_row.temperature_c < pkg_rules.c_temp_min OR p_row.temperature_c > pkg_rules.c_temp_max
           OR LEAST(p_row.mq2, p_row.mq3, p_row.mq4, p_row.mq5,
                    p_row.mq135, p_row.mq136, p_row.mq137, p_row.mq138) < pkg_rules.c_mq_min
           OR GREATEST(p_row.mq2, p_row.mq3, p_row.mq4, p_row.mq5,
                       p_row.mq135, p_row.mq136, p_row.mq137, p_row.mq138) > pkg_rules.c_mq_max
           OR p_row.tvc_lab < 0 OR p_row.tvc_lab > 10
           OR p_row.class_id NOT IN (1, 2, 3, 4) OR p_row.minute_no < 1 THEN
            o_detail := 'A value is outside its possible range';
            RETURN 'OUT_OF_RANGE';
        END IF;

        IF p_stg.copy_no > 1 THEN
            o_detail := 'Same minute and same 10 values as an earlier row (copy ' || p_stg.copy_no || ')';
            RETURN 'DUPLICATE_ROW';
        END IF;

        IF p_row.minute_no < g_prev.minute_no THEN
            o_detail := 'Minute ' || p_row.minute_no || ' comes after minute ' || g_prev.minute_no;
            RETURN 'OUT_OF_SEQUENCE';
        END IF;

        IF p_row.class_id <> pkg_predict.class_for_tvc(p_row.tvc_lab) THEN
            o_detail := 'Class ' || p_row.class_id || ' but TVC ' || p_row.tvc_lab || ' is in class ' ||
                        pkg_predict.class_for_tvc(p_row.tvc_lab);
            RETURN 'CLASS_MISMATCH';
        END IF;

        RETURN NULL;
    END check_row;


    FUNCTION jumped (p_old IN NUMBER, p_new IN NUMBER) RETURN VARCHAR2 IS
    BEGIN
        IF p_old > 0 AND ABS(p_new - p_old) / p_old * 100 > pkg_rules.c_max_jump_pct THEN
            RETURN 'Y';
        END IF;
        RETURN 'N';
    END jumped;


    PROCEDURE prepare_good_row (p_row IN OUT sensor_readings%ROWTYPE, p_user_id IN NUMBER) IS
    BEGIN
        IF LEAST(p_row.mq2, p_row.mq3, p_row.mq4, p_row.mq5,
                 p_row.mq135, p_row.mq136, p_row.mq137, p_row.mq138) = 0 THEN
            p_row.quality_flag := 'SENSOR_ZERO';
            g_zero := g_zero + 1;
        ELSIF jumped(g_prev.mq2, p_row.mq2) = 'Y' OR jumped(g_prev.mq3, p_row.mq3) = 'Y'
           OR jumped(g_prev.mq4, p_row.mq4) = 'Y' OR jumped(g_prev.mq5, p_row.mq5) = 'Y'
           OR jumped(g_prev.mq135, p_row.mq135) = 'Y' OR jumped(g_prev.mq136, p_row.mq136) = 'Y'
           OR jumped(g_prev.mq137, p_row.mq137) = 'Y' OR jumped(g_prev.mq138, p_row.mq138) = 'Y' THEN
            p_row.quality_flag := 'SPIKE';
            g_spike := g_spike + 1;
        ELSE
            p_row.quality_flag := 'OK';
        END IF;

        IF p_row.minute_no = g_prev.minute_no THEN
            g_seq := g_seq + 1;
        ELSE
            g_seq := 1;
        END IF;

        IF p_row.class_id > g_prev.class_id THEN
            IF g_changes IS NOT NULL THEN
                g_changes := g_changes || ', ';
            END IF;
            g_changes := g_changes || g_prev.class_id || '->' || p_row.class_id ||
                         ' at minute ' || p_row.minute_no;
        END IF;

        p_row.session_id    := g_session_id;
        p_row.seq_in_minute := g_seq;
        p_row.source        := 'LOADED';
        p_row.load_run_id   := g_run_id;
        p_row.entered_by    := p_user_id;
        p_row.read_at       := TRUNC(SYSDATE) + 6 / 24 + (p_row.minute_no - 1) / 1440;

        g_prev := p_row;
    END prepare_good_row;


    PROCEDURE finish_run IS
        v_batch_id NUMBER;
    BEGIN
        IF g_test_run = 'N' THEN
            UPDATE monitoring_sessions
            SET    status = 'CLOSED', ended_at = SYSDATE, reading_count = g_loaded,
                   first_minute_no = 1, last_minute_no = g_prev.minute_no,
                   last_tvc_est = g_prev.tvc_lab
            WHERE  session_id = g_session_id;

            v_batch_id := pkg_lookup.batch_id_of('REF-0001');
            UPDATE beef_batches
            SET    current_class_id = g_prev.class_id, last_tvc_est = g_prev.tvc_lab,
                   last_reading_at = g_prev.read_at, status = 'QUARANTINED'
            WHERE  batch_id = v_batch_id;
        END IF;

        UPDATE load_runs
        SET    finished_at = SYSDATE, status = 'DONE',
               rows_read = g_read, rows_loaded = g_loaded, rows_rejected = g_rejected,
               rows_zero_flag = g_zero, rows_spike_flag = g_spike,
               message = 'Class changes found: ' || NVL(g_changes, 'none')
        WHERE  load_run_id = g_run_id;

        pkg_security.write_audit('LOAD', 'LOAD_RUNS', g_run_id, NULL,
                                 g_loaded || ' loaded, ' || g_rejected || ' rejected',
                                 'File ' || c_real_file || ' (test run: ' || g_test_run || ')');
        COMMIT;
    END finish_run;


    PROCEDURE save_batch (p_good IN t_good_tab, p_rejects IN t_reject_tab) IS
    BEGIN
        IF g_test_run = 'N' THEN
            FORALL i IN 1 .. p_good.COUNT
                INSERT INTO sensor_readings
                       (session_id, minute_no, seq_in_minute, src_row_no, read_at, temperature_c, humidity_pct,
                        mq2, mq3, mq4, mq5, mq135, mq136, mq137, mq138, tvc_lab, class_id,
                        source, quality_flag, load_run_id, entered_by)
                VALUES (p_good(i).session_id, p_good(i).minute_no, p_good(i).seq_in_minute, p_good(i).src_row_no,
                        p_good(i).read_at, p_good(i).temperature_c, p_good(i).humidity_pct,
                        p_good(i).mq2, p_good(i).mq3, p_good(i).mq4, p_good(i).mq5,
                        p_good(i).mq135, p_good(i).mq136, p_good(i).mq137, p_good(i).mq138,
                        p_good(i).tvc_lab, p_good(i).class_id, p_good(i).source, p_good(i).quality_flag,
                        p_good(i).load_run_id, p_good(i).entered_by);
        END IF;

        FORALL i IN 1 .. p_rejects.COUNT
            INSERT INTO load_rejects
                   (load_run_id, reason_code, reason_detail, src_row_no, raw_minute, raw_temp, raw_humidity,
                    raw_mq2, raw_mq3, raw_mq4, raw_mq5, raw_mq135, raw_mq136, raw_mq137, raw_mq138,
                    raw_class, raw_tvc)
            VALUES (p_rejects(i).load_run_id, p_rejects(i).reason_code, p_rejects(i).reason_detail,
                    p_rejects(i).src_row_no, p_rejects(i).raw_minute, p_rejects(i).raw_temp,
                    p_rejects(i).raw_humidity, p_rejects(i).raw_mq2, p_rejects(i).raw_mq3, p_rejects(i).raw_mq4,
                    p_rejects(i).raw_mq5, p_rejects(i).raw_mq135, p_rejects(i).raw_mq136, p_rejects(i).raw_mq137,
                    p_rejects(i).raw_mq138, p_rejects(i).raw_class, p_rejects(i).raw_tvc);

        COMMIT;
    END save_batch;


    PROCEDURE make_reject (p_stg IN c_stg%ROWTYPE, p_reason IN VARCHAR2, p_detail IN VARCHAR2,
                           p_rej OUT load_rejects%ROWTYPE) IS
    BEGIN
        p_rej.load_run_id   := g_run_id;
        p_rej.reason_code   := p_reason;
        p_rej.reason_detail := p_detail;
        p_rej.src_row_no    := p_stg.src_row_no;
        p_rej.raw_minute    := p_stg.minute_no;
        p_rej.raw_temp      := p_stg.temperature_c;
        p_rej.raw_humidity  := p_stg.humidity_pct;
        p_rej.raw_mq2       := p_stg.mq2;
        p_rej.raw_mq3       := p_stg.mq3;
        p_rej.raw_mq4       := p_stg.mq4;
        p_rej.raw_mq5       := p_stg.mq5;
        p_rej.raw_mq135     := p_stg.mq135;
        p_rej.raw_mq136     := p_stg.mq136;
        p_rej.raw_mq137     := p_stg.mq137;
        p_rej.raw_mq138     := p_stg.mq138;
        p_rej.raw_class     := p_stg.class_label;
        p_rej.raw_tvc       := p_stg.tvc;
    END make_reject;


    PROCEDURE run_load (p_user_id IN NUMBER, p_test_file IN VARCHAR2 DEFAULT 'N') IS
        v_rows    t_stg_tab;
        v_good    t_good_tab;
        v_rejects t_reject_tab;
        v_row     sensor_readings%ROWTYPE;
        v_reason  VARCHAR2(20);
        v_detail  VARCHAR2(400);
        v_error   VARCHAR2(400);
        v_code    NUMBER;
    BEGIN
        pkg_security.check_access(p_user_id, 'RUN_LOAD');
        DBMS_SESSION.SET_NLS('NLS_NUMERIC_CHARACTERS', '''.,''');

        g_test_run := UPPER(NVL(p_test_file, 'N'));
        g_loaded := 0;  g_rejected := 0;  g_zero := 0;  g_spike := 0;
        g_seq := 0;     g_changes := NULL; g_prev := NULL;
        start_run(p_user_id);

        IF g_test_run = 'N' THEN
            prepare_reference;
        END IF;

        g_loading := TRUE;

        OPEN c_stg(g_run_id);
        LOOP
            FETCH c_stg BULK COLLECT INTO v_rows LIMIT c_batch_limit;
            EXIT WHEN v_rows.COUNT = 0;
            v_good.DELETE;
            v_rejects.DELETE;

            FOR i IN 1 .. v_rows.COUNT LOOP
                v_row := NULL;
                v_reason := check_row(v_rows(i), v_row, v_detail);
                IF v_reason IS NULL THEN
                    prepare_good_row(v_row, p_user_id);
                    v_good(v_good.COUNT + 1) := v_row;
                ELSE
                    make_reject(v_rows(i), v_reason, v_detail, v_rejects(v_rejects.COUNT + 1));
                END IF;
            END LOOP;

            save_batch(v_good, v_rejects);
            g_loaded   := g_loaded + v_good.COUNT;
            g_rejected := g_rejected + v_rejects.COUNT;
        END LOOP;
        CLOSE c_stg;

        g_loading := FALSE;
        finish_run;
        print_report(g_run_id);
    EXCEPTION
        WHEN OTHERS THEN
            g_loading := FALSE;
            v_code  := SQLCODE;
            v_error := SUBSTR(SQLERRM, 1, 400);
            ROLLBACK;
            UPDATE load_runs SET status = 'FAILED', finished_at = SYSDATE, message = v_error
            WHERE  load_run_id = g_run_id;
            COMMIT;
            IF v_code BETWEEN -20999 AND -20000 THEN
                RAISE;
            END IF;
            RAISE_APPLICATION_ERROR(-20060, 'The load failed: ' || v_error ||
                ' Check that the CSV file is in the COLDWATCH_PY_DATA folder.');
    END run_load;


    PROCEDURE print_report (p_load_run_id IN NUMBER) IS
        CURSOR c_reasons IS
            SELECT reason_code, COUNT(*) AS row_count
            FROM   load_rejects
            WHERE  load_run_id = p_load_run_id
            GROUP  BY reason_code
            ORDER  BY COUNT(*) DESC;
        v_reason  c_reasons%ROWTYPE;
        v_run     load_runs%ROWTYPE;
        v_seconds NUMBER;
    BEGIN
        SELECT * INTO v_run FROM load_runs WHERE load_run_id = p_load_run_id;
        v_seconds := ROUND((v_run.finished_at - v_run.started_at) * 86400);

        DBMS_OUTPUT.PUT_LINE('Load run ' || v_run.load_run_id || ' started ' ||
                             TO_CHAR(v_run.started_at, 'DD-MON-YYYY HH24:MI:SS') || ' (' || v_run.file_name || ')');
        DBMS_OUTPUT.PUT_LINE('Rows read from staging .......... ' || TO_CHAR(v_run.rows_read, 'FM999,999'));
        IF v_run.file_name LIKE 'TEST%' THEN
            DBMS_OUTPUT.PUT_LINE('Rows that passed every check .... ' || TO_CHAR(v_run.rows_loaded, 'FM999,999') ||
                                 '  (TEST run: nothing written to SENSOR_READINGS)');
        ELSE
            DBMS_OUTPUT.PUT_LINE('Rows loaded into SENSOR_READINGS  ' || TO_CHAR(v_run.rows_loaded, 'FM999,999'));
        END IF;
        DBMS_OUTPUT.PUT_LINE('  of which flagged SENSOR_ZERO .. ' || TO_CHAR(v_run.rows_zero_flag, 'FM999,999'));
        DBMS_OUTPUT.PUT_LINE('  of which flagged SPIKE ........ ' || TO_CHAR(v_run.rows_spike_flag, 'FM999,999'));
        DBMS_OUTPUT.PUT_LINE('Rows rejected ................... ' || TO_CHAR(v_run.rows_rejected, 'FM999,999'));

        DBMS_OUTPUT.PUT_LINE('Rejected by reason:');
        OPEN c_reasons;
        LOOP
            FETCH c_reasons INTO v_reason;
            EXIT WHEN c_reasons%NOTFOUND;
            DBMS_OUTPUT.PUT_LINE('  ' || RPAD(v_reason.reason_code || ' ', 30, '.') || ' ' ||
                                 TO_CHAR(v_reason.row_count, 'FM999,999'));
        END LOOP;
        CLOSE c_reasons;

        DBMS_OUTPUT.PUT_LINE(v_run.message);
        DBMS_OUTPUT.PUT_LINE('Load finished in ' || v_seconds || ' s (BULK COLLECT LIMIT ' ||
                             c_batch_limit || ', FORALL)');
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(-20040, 'Load run ' || p_load_run_id || ' does not exist.');
    END print_report;

END pkg_load;
/
