CREATE OR REPLACE PACKAGE pkg_ai AS
    PROCEDURE ask (p_question  IN  VARCHAR2,
                   o_scope     OUT VARCHAR2,
                   o_sql       OUT VARCHAR2,
                   o_view      OUT VARCHAR2,
                   o_row_count OUT NUMBER,
                   o_answer    OUT VARCHAR2);
END pkg_ai;
/

CREATE OR REPLACE PACKAGE BODY pkg_ai AS

    c_url    CONSTANT VARCHAR2(200) := 'http://&ollama_host:&ollama_port/api/chat';
    c_model  CONSTANT VARCHAR2(100) := '&ollama_model';
    c_owner  CONSTANT VARCHAR2(30)  := UPPER('&cw_user');
    c_nl     CONSTANT VARCHAR2(1)   := CHR(10);

    c_allowed CONSTANT VARCHAR2(400) :=
        ',V_AI_BATCHES,V_AI_FRESHNESS_HOURLY,V_AI_CLASS_SUMMARY,V_AI_SENSOR_CORRELATION,' ||
        'V_AI_ALERTS,V_AI_MODEL_ACCURACY,V_AI_DATA_QUALITY,';

    c_can_answer CONSTANT VARCHAR2(300) :=
        'I can answer questions about beef batches, freshness classes, how long beef stays fresh, ' ||
        'the gas sensors, alerts, the prediction methods and the quality of the loaded data.';


    FUNCTION sql_prompt RETURN VARCHAR2 IS
    BEGIN
        RETURN
        'You write Oracle SQL for ColdWatch, a beef freshness monitoring system used by butchers and food-safety inspectors in Kigali.' || c_nl ||
        'First decide the scope of the user''s question:' || c_nl ||
        '- IN_SCOPE: about beef freshness or spoilage, the reference beef run, batches, freshness classes, TVC, gas sensors, chamber temperature or humidity, alerts, the prediction methods, or the quality of the loaded data.' || c_nl ||
        '- OFF_TOPIC: anything else, for example sport, football, money, inflation, politics, weather, news, people, general knowledge, poems, jokes, programming.' || c_nl ||
        '- GREETING: hello, hi, thanks, or "what can you do".' || c_nl ||
        'For IN_SCOPE write ONE Oracle SELECT that answers the question, using ONLY these views and columns:' || c_nl ||
        'v_ai_batches(batch_code, site_name, status, class_name, last_tvc_est, minutes_to_spoil) = live beef batches at butcheries. batch_code looks like B-0001. status is REGISTERED, MONITORING, QUARANTINED, SOLD or DISPOSED. class_name is EXCELLENT, GOOD, ACCEPTABLE or SPOILED.' || c_nl ||
        'v_ai_freshness_hourly(hour_no, avg_tvc, class_name, avg_temperature_c, avg_humidity_pct, avg_mq135, avg_mq136, avg_mq137, avg_mq138, avg_mq4) = the reference beef run, one row per hour (hour 1 to 29).' || c_nl ||
        'v_ai_class_summary(class_name, first_minute, last_minute, minutes_in_class, hours_in_class, avg_tvc) = how long the reference beef stayed in each freshness class. The minutes_in_class of EXCELLENT is the time before it became GOOD.' || c_nl ||
        'v_ai_sensor_correlation(sensor_code, target_gases, corr_with_tvc, zero_reading_pct) = how well each gas sensor (MQ2, MQ3, MQ4, MQ5, MQ135, MQ136, MQ137, MQ138) follows spoilage. The best sensor has the highest corr_with_tvc.' || c_nl ||
        'v_ai_alerts(batch_code, alert_type, severity, status, created_at, ack_minutes) = alerts. alert_type is CLASS_UP, SPOILED, PREDICTED_SPOIL, HIGH_TEMP or SENSOR_FAULT. status is OPEN, ACKNOWLEDGED or CLOSED.' || c_nl ||
        'v_ai_model_accuracy(method_code, feature_name, mae, rmse, class_accuracy_pct, is_active, test_minutes) = the two prediction methods TIME_TREND and SENSOR_REGRESSION. The better method has the lower mae.' || c_nl ||
        'v_ai_data_quality(category, reason_code, row_count) = what the data load did. category is READ, LOADED, REJECTED, FLAGGED or ZERO_BY_SENSOR. reason_code is ROWS_IN_FILE, ROWS_LOADED, DUPLICATE_ROW, SENSOR_READ_FAIL, SENSOR_ZERO, SPIKE, MQ4, MQ135 or MQ138.' || c_nl ||
        'SQL rules: one SELECT only, no semicolon, no comments, no sub-queries, write text values in UPPER case, never invent a column.' || c_nl ||
        'Reply ONLY with JSON: {"scope": "IN_SCOPE" or "OFF_TOPIC" or "GREETING", "sql": "the SELECT, or an empty string"}' || c_nl ||
        'Examples:' || c_nl ||
        'Question: how long did the beef stay excellent? -> {"scope": "IN_SCOPE", "sql": "SELECT class_name, minutes_in_class, hours_in_class FROM v_ai_class_summary WHERE class_name = ''EXCELLENT''"}' || c_nl ||
        'Question: which batches will spoil soon? -> {"scope": "IN_SCOPE", "sql": "SELECT batch_code, site_name, class_name, minutes_to_spoil FROM v_ai_batches WHERE minutes_to_spoil IS NOT NULL ORDER BY minutes_to_spoil"}' || c_nl ||
        'Question: what is the TVC of batch B-0001? -> {"scope": "IN_SCOPE", "sql": "SELECT batch_code, class_name, last_tvc_est FROM v_ai_batches WHERE batch_code = ''B-0001''"}' || c_nl ||
        'Question: what is the inflation rate in Rwanda? -> {"scope": "OFF_TOPIC", "sql": ""}' || c_nl ||
        'Question: who won the match yesterday? -> {"scope": "OFF_TOPIC", "sql": ""}' || c_nl ||
        'Question: hello, what can you do? -> {"scope": "GREETING", "sql": ""}';
    END sql_prompt;


    FUNCTION chat (p_system IN VARCHAR2, p_user IN VARCHAR2, p_json IN VARCHAR2, p_temperature IN NUMBER)
        RETURN VARCHAR2 IS
        v_body     JSON_OBJECT_T := JSON_OBJECT_T();
        v_messages JSON_ARRAY_T  := JSON_ARRAY_T();
        v_message  JSON_OBJECT_T;
        v_options  JSON_OBJECT_T := JSON_OBJECT_T();
        v_text     VARCHAR2(32767);
        v_request  UTL_HTTP.REQ;
        v_response UTL_HTTP.RESP;
        v_reply    CLOB;
        v_chunk    VARCHAR2(32767);
    BEGIN
        v_message := JSON_OBJECT_T();
        v_message.put('role', 'system');
        v_message.put('content', p_system);
        v_messages.append(v_message);
        v_message := JSON_OBJECT_T();
        v_message.put('role', 'user');
        v_message.put('content', p_user);
        v_messages.append(v_message);

        v_options.put('temperature', p_temperature);
        v_options.put('num_ctx', 4096);
        v_body.put('model', c_model);
        v_body.put('stream', FALSE);
        v_body.put('keep_alive', '30m');
        v_body.put('messages', v_messages);
        v_body.put('options', v_options);
        IF p_json = 'Y' THEN
            v_body.put('format', 'json');
        END IF;
        v_text := v_body.to_string;

        UTL_HTTP.SET_TRANSFER_TIMEOUT(300);
        v_request := UTL_HTTP.BEGIN_REQUEST(c_url, 'POST', 'HTTP/1.1');
        UTL_HTTP.SET_HEADER(v_request, 'Content-Type', 'application/json; charset=utf-8');
        UTL_HTTP.SET_HEADER(v_request, 'Content-Length', UTL_RAW.LENGTH(UTL_RAW.CAST_TO_RAW(v_text)));
        UTL_HTTP.WRITE_RAW(v_request, UTL_RAW.CAST_TO_RAW(v_text));

        v_response := UTL_HTTP.GET_RESPONSE(v_request);
        UTL_HTTP.SET_BODY_CHARSET(v_response, 'UTF-8');
        DBMS_LOB.CREATETEMPORARY(v_reply, TRUE);
        BEGIN
            LOOP
                UTL_HTTP.READ_TEXT(v_response, v_chunk, 32767);
                DBMS_LOB.WRITEAPPEND(v_reply, LENGTH(v_chunk), v_chunk);
            END LOOP;
        EXCEPTION
            WHEN UTL_HTTP.END_OF_BODY THEN
                UTL_HTTP.END_RESPONSE(v_response);
        END;
        IF v_response.status_code <> 200 THEN
            RAISE_APPLICATION_ERROR(-20050, 'The AI service answered with HTTP ' || v_response.status_code ||
                                    '. Check that the model ' || c_model || ' is pulled in Ollama.');
        END IF;

        RETURN DBMS_LOB.SUBSTR(JSON_OBJECT_T.parse(v_reply).get_object('message').get_clob('content'), 4000, 1);
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = -20050 THEN
                RAISE;
            END IF;
            RAISE_APPLICATION_ERROR(-20050, 'The AI service is not available. Start Ollama and try again.');
    END chat;


    FUNCTION unsafe_reason (p_sql IN VARCHAR2) RETURN VARCHAR2 IS
        v_up    VARCHAR2(4000);
        v_rest  VARCHAR2(4000);
        v_name  VARCHAR2(200);
        v_pos   NUMBER;
        v_words SYS.ODCIVARCHAR2LIST := SYS.ODCIVARCHAR2LIST(
                    'INSERT', 'UPDATE', 'DELETE', 'MERGE', 'DROP', 'ALTER', 'CREATE', 'GRANT', 'REVOKE',
                    'TRUNCATE', 'EXECUTE', 'BEGIN', 'DECLARE', 'COMMIT', 'ROLLBACK');
    BEGIN
        v_up := ' ' || TRANSLATE(UPPER(p_sql), CHR(10) || CHR(13) || CHR(9) || '(),', '      ') || ' ';

        IF LTRIM(v_up) NOT LIKE 'SELECT %' AND LTRIM(v_up) NOT LIKE 'WITH %' THEN
            RETURN 'it is not a SELECT';
        END IF;

        IF INSTR(v_up, ';') > 0 OR INSTR(v_up, '--') > 0 OR INSTR(v_up, '/*') > 0 THEN
            RETURN 'it contains ; or a comment';
        END IF;

        FOR i IN 1 .. v_words.COUNT LOOP
            IF INSTR(v_up, ' ' || v_words(i) || ' ') > 0 THEN
                RETURN 'it contains the word ' || v_words(i);
            END IF;
        END LOOP;
        IF INSTR(v_up, 'DBMS_') > 0 OR INSTR(v_up, 'UTL_') > 0 THEN
            RETURN 'it calls a database package';
        END IF;

        v_up := REPLACE(REPLACE(v_up, ' JOIN ', ' FROM '), c_owner || '.', '');
        v_pos := INSTR(v_up, ' FROM ');
        WHILE v_pos > 0 LOOP
            v_rest := LTRIM(SUBSTR(v_up, v_pos + 6));
            v_name := SUBSTR(v_rest, 1, INSTR(v_rest, ' ') - 1);
            IF INSTR(c_allowed, ',' || v_name || ',') = 0 THEN
                RETURN 'it reads ' || v_name || ', which is not a v_ai_* view';
            END IF;
            v_pos := INSTR(v_up, ' FROM ', v_pos + 1);
        END LOOP;

        RETURN NULL;
    END unsafe_reason;


    FUNCTION first_view (p_sql IN VARCHAR2) RETURN VARCHAR2 IS
        v_up   VARCHAR2(4000) := UPPER(p_sql) || ' ';
        v_pos  NUMBER;
        v_end  NUMBER;
    BEGIN
        v_pos := INSTR(v_up, 'V_AI_');
        IF v_pos = 0 THEN
            RETURN NULL;
        END IF;

        v_end := v_pos;
        WHILE SUBSTR(v_up, v_end, 1) BETWEEN 'A' AND 'Z' OR SUBSTR(v_up, v_end, 1) = '_' LOOP
            v_end := v_end + 1;
        END LOOP;
        RETURN LOWER(SUBSTR(v_up, v_pos, v_end - v_pos));
    END first_view;


    FUNCTION run_query (p_sql IN VARCHAR2, o_count OUT NUMBER) RETURN VARCHAR2 IS
        v_sql       VARCHAR2(4000);
        v_cursor_id INTEGER;
        v_col_count INTEGER;
        v_columns   DBMS_SQL.DESC_TAB2;
        v_value     VARCHAR2(4000);
        v_ignore    INTEGER;
        v_rows      JSON_ARRAY_T := JSON_ARRAY_T();
        v_one_row   JSON_OBJECT_T;
    BEGIN
        v_sql := REPLACE(REPLACE(p_sql, LOWER(c_owner) || '.', ''), c_owner || '.', '');
        v_sql := REPLACE(REPLACE(v_sql, 'v_ai_', LOWER(c_owner) || '.v_ai_'), 'V_AI_', c_owner || '.V_AI_');
        v_sql := 'SELECT * FROM (' || v_sql || ') WHERE ROWNUM <= 50';

        v_cursor_id := DBMS_SQL.OPEN_CURSOR;
        DBMS_SQL.PARSE(v_cursor_id, v_sql, DBMS_SQL.NATIVE);
        DBMS_SQL.DESCRIBE_COLUMNS2(v_cursor_id, v_col_count, v_columns);
        FOR i IN 1 .. v_col_count LOOP
            DBMS_SQL.DEFINE_COLUMN(v_cursor_id, i, v_value, 4000);
        END LOOP;
        v_ignore := DBMS_SQL.EXECUTE(v_cursor_id);

        o_count := 0;
        WHILE DBMS_SQL.FETCH_ROWS(v_cursor_id) > 0 LOOP
            o_count   := o_count + 1;
            v_one_row := JSON_OBJECT_T();
            FOR i IN 1 .. v_col_count LOOP
                DBMS_SQL.COLUMN_VALUE(v_cursor_id, i, v_value);
                IF SUBSTR(v_value, 1, 1) = '.' THEN
                    v_value := '0' || v_value;
                ELSIF SUBSTR(v_value, 1, 2) = '-.' THEN
                    v_value := '-0' || SUBSTR(v_value, 2);
                END IF;
                v_one_row.put(LOWER(v_columns(i).col_name), v_value);
            END LOOP;
            v_rows.append(v_one_row);
        END LOOP;

        DBMS_SQL.CLOSE_CURSOR(v_cursor_id);
        RETURN v_rows.to_string;
    EXCEPTION
        WHEN OTHERS THEN
            IF DBMS_SQL.IS_OPEN(v_cursor_id) THEN
                DBMS_SQL.CLOSE_CURSOR(v_cursor_id);
            END IF;
            RAISE;
    END run_query;


    FUNCTION polite_refusal (p_question IN VARCHAR2) RETURN VARCHAR2 IS
        v_reply VARCHAR2(4000);
    BEGIN
        v_reply := chat('In 2 or 3 friendly sentences, tell the user this question is outside ColdWatch, which only knows ' ||
                        'beef freshness, batches, sensor readings, alerts and spoilage predictions. Do NOT answer or guess ' ||
                        'the question. Suggest two questions they could ask ColdWatch instead. Do not use any digits.',
                        'Question: ' || p_question, 'N', 0.7);

        IF v_reply IS NULL OR LENGTH(v_reply) > 400
           OR TRANSLATE(v_reply, '0123456789', '##########') <> v_reply THEN
            v_reply := 'Sorry, that is outside what ColdWatch knows. I only know about beef freshness. ' ||
                       'You could ask which batches are at risk today, or which gas sensor tracks spoilage best.';
        END IF;
        RETURN TRIM(v_reply);
    END polite_refusal;


    PROCEDURE get_sql (p_question IN VARCHAR2, p_hint IN VARCHAR2, o_scope OUT VARCHAR2, o_sql OUT VARCHAR2) IS
        v_reply JSON_OBJECT_T;
    BEGIN
        v_reply := JSON_OBJECT_T.parse(chat(sql_prompt, 'Question: ' || p_question || p_hint, 'Y', 0));

        o_scope := UPPER(v_reply.get_string('scope'));
        o_sql   := RTRIM(TRIM(v_reply.get_string('sql')), ';');
    END get_sql;


    PROCEDURE ask (p_question  IN  VARCHAR2,
                   o_scope     OUT VARCHAR2,
                   o_sql       OUT VARCHAR2,
                   o_view      OUT VARCHAR2,
                   o_row_count OUT NUMBER,
                   o_answer    OUT VARCHAR2) IS
        v_reason VARCHAR2(400);
        v_rows   VARCHAR2(32767);
        v_error  VARCHAR2(400);
    BEGIN
        get_sql(p_question, NULL, o_scope, o_sql);
        o_row_count := 0;

        IF o_scope = 'GREETING' THEN
            o_answer := 'Hello! I am the ColdWatch assistant. ' || c_can_answer;
        ELSIF o_scope = 'OFF_TOPIC' OR o_sql IS NULL THEN
            o_scope  := 'OFF_TOPIC';
            o_sql    := NULL;
            o_answer := polite_refusal(p_question);
        ELSE
            o_scope  := 'IN_SCOPE';
            v_reason := unsafe_reason(o_sql);
            IF v_reason IS NOT NULL THEN
                RAISE_APPLICATION_ERROR(-20051, 'The AI query was refused because ' || v_reason ||
                                        '. Please ask in another way.');
            END IF;

            BEGIN
                v_rows := run_query(o_sql, o_row_count);
            EXCEPTION
                WHEN OTHERS THEN
                    v_error := SUBSTR(SQLERRM, 1, 200);
                    get_sql(p_question, c_nl || 'Your previous SQL was: ' || o_sql || c_nl ||
                            'It failed with: ' || v_error || c_nl || 'Write a corrected query.', o_scope, o_sql);
                    v_reason := unsafe_reason(o_sql);
                    IF v_reason IS NOT NULL THEN
                        RAISE_APPLICATION_ERROR(-20051, 'The AI query was refused because ' || v_reason ||
                                                '. Please ask in another way.');
                    END IF;
                    o_scope := 'IN_SCOPE';
                    v_rows  := run_query(o_sql, o_row_count);
            END;
            o_view := first_view(o_sql);

            IF o_row_count = 0 THEN
                o_scope  := 'IN_SCOPE_NO_DATA';
                o_answer := 'ColdWatch has no record that answers this question (checked ' || o_view || '). ' || c_can_answer;
            ELSE
                o_answer := chat('You are the ColdWatch assistant. The rows below are the result of a database query made for the question. ' ||
                                 'Answer the question in 1 to 3 short sentences using ONLY these rows. ' ||
                                 'Copy the numbers exactly as they appear in the rows. Do not add any fact that is not in the rows. ' ||
                                 'End with (source: ' || o_view || ').',
                                 'Question: ' || p_question || c_nl || 'View: ' || o_view || c_nl || 'Rows (JSON): ' ||
                                 SUBSTR(v_rows, 1, 6000), 'N', 0);
            END IF;
        END IF;

        o_answer := REPLACE(REPLACE(TRIM(o_answer), '**', ''), UNISTR('\2019'), '''');
        o_answer := REPLACE(REPLACE(o_answer, UNISTR('\2014'), '-'), UNISTR('\2013'), '-');
    END ask;

END pkg_ai;
/

GRANT EXECUTE ON pkg_ai TO &cw_user;
