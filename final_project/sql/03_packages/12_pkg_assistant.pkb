CREATE OR REPLACE PACKAGE BODY pkg_assistant AS

    PROCEDURE ask (p_user_id IN NUMBER, p_question IN VARCHAR2) IS
        v_scope  VARCHAR2(30);
        v_sql    VARCHAR2(4000);
        v_view   VARCHAR2(60);
        v_rows   NUMBER;
        v_answer VARCHAR2(4000);
        v_error  VARCHAR2(4000);
    BEGIN
        pkg_security.check_access(p_user_id, 'ASK_AI');

        IF p_question IS NULL OR LENGTH(TRIM(p_question)) < 2 THEN
            RAISE_APPLICATION_ERROR(-20014, 'Please type a question.');
        END IF;

        BEGIN
            ai_reader_py.pkg_ai.ask(SUBSTR(p_question, 1, 1000), v_scope, v_sql, v_view, v_rows, v_answer);
        EXCEPTION
            WHEN OTHERS THEN
                v_error := SQLERRM;
                INSERT INTO ai_query_log (asked_by, question, scope_label, answer)
                VALUES (p_user_id, SUBSTR(p_question, 1, 1000), 'ERROR', SUBSTR(v_error, 1, 4000));
                COMMIT;
                RAISE;
        END;

        INSERT INTO ai_query_log (asked_by, question, scope_label, generated_sql, source_view, answer)
        VALUES (p_user_id, SUBSTR(p_question, 1, 1000), v_scope, v_sql, v_view, v_answer);
        COMMIT;

        DBMS_OUTPUT.PUT_LINE('Answer: ' || v_answer);
        DBMS_OUTPUT.PUT_LINE('Scope: ' || v_scope || ' | view: ' || NVL(v_view, '-') || ' | rows: ' || v_rows ||
                             ' | connected as AI_READER_PY (read-only)');
        IF v_sql IS NOT NULL THEN
            DBMS_OUTPUT.PUT_LINE('SQL: ' || v_sql);
        END IF;
    END ask;

END pkg_assistant;
/
