-- PKG_ASK (schema URUGO_API, phase 8): Ask UHIS. A question in normal words, answered by the
-- local model (Ollama, qwen2.5:3b) from the LIVE data of the database. Decision D22.
--
--   1. CLASSIFY  question + the student's classify prompt -> the model answers only JSON:
--                {"area": "<a data area or NONE>", "districts": [names in the question],
--                 "sort_by": "<column the question ranks by>", "order": "highest|lowest"}
--   2. FACTS     URUGO.PKG_ASK_DATA reads that area's data NOW (role-checked; a district
--                officer gets only their district), narrows it to what the question needs
--                (D24: named districts, or the top 5 by sort_by) and returns it as JSON
--   3. ANSWER    question + facts + the student's answer prompt -> the model writes the answer
--   NONE, an unknown area or a role that may not see the area -> refused, no second model call.
--   Every question is logged in AI_QUERY_LOG (question, area, facts, answer, prompt, refused).
--
-- Safety: the model never writes SQL and never sees a table; it can only pick an area from a
-- fixed list, and this schema has no table rights at all (D20). The network ACL of phase 0
-- lets URUGO_API call localhost:11434 only.
-- Install as URUGO_API (08_api/install_api.sql).

CREATE OR REPLACE PACKAGE pkg_ask AS
  c_url   CONSTANT VARCHAR2(100) := 'http://localhost:11434/api/generate';
  c_model CONSTANT VARCHAR2(40)  := 'qwen2.5:3b';

  -- One call to the model. p_json_mode = TRUE forces a JSON reply (Ollama "format":"json").
  -- Raises -20301 when Ollama does not answer.
  FUNCTION call_model (p_prompt CLOB, p_json_mode BOOLEAN DEFAULT FALSE) RETURN CLOB;

  -- The whole flow above. Needs a login (any role). Returns the answer text.
  FUNCTION ask (p_question VARCHAR2) RETURN CLOB;

  -- Loads the model into memory (the first call takes about 20 s); used before a demo.
  PROCEDURE warm_up;
END pkg_ask;
/
SHOW ERRORS PACKAGE pkg_ask

CREATE OR REPLACE PACKAGE BODY pkg_ask AS

  c_refusal CONSTANT VARCHAR2(400) :=
    'UHIS has no data to answer that question. Ask about: district need (poverty, health, water, ' ||
    'sanitation, Mutuelle), social protection support, the 2027 poverty forecast, water and electricity ' ||
    'connections, budget scenarios, alerts, or the data import.';

  -- HELP: questions about UHIS itself or about the date are answered HERE, in PL/SQL, without
  -- the model: instant, always the same, and the date is the database's own (SYSDATE).
  -- Only when the question has no data word: "which district can we fund? and who are you"
  -- still goes to the model, so its data part is answered.
  c_help_words CONSTANT VARCHAR2(400) :=
    -- Oracle regular expressions have no word-boundary code: (^|[^a-z]) and ([^a-z]|$) do its job
    '(who|what) are you|your name|what can (you|i) (do|ask)|how (do|can) (i|you) use|'
    || '^(hi|hello|hey|muraho)([^a-z]|$)|(^|[^a-z])(help|date|today)([^a-z]|$)|what day|time is it';
  c_data_words CONSTANT VARCHAR2(400) :=
    'district|province|poverty|poor|need|support|forecast|water|electric|sanitation|health|scenario|budget|alert|'
    || 'mutuelle|import|household|fund|allocat|connect|programme|program';

  FUNCTION help_reply RETURN VARCHAR2 IS
  BEGIN
    RETURN 'I am Ask UHIS, the assistant of the URUGO Household Intelligence System. I answer from the '
        || 'live UHIS data your role may see: district need (poverty, health, water, sanitation, Mutuelle), '
        || 'social protection support, the 2027 poverty forecast, water and electricity connections, budget '
        || 'scenarios, alerts and the data import. Today is '
        || TO_CHAR(SYSDATE, 'FMDay DD Month YYYY', 'NLS_DATE_LANGUAGE=ENGLISH')
        || ' (database date). You are logged in as ' || urugo.pkg_security.current_username
        || ' (' || urugo.pkg_security.current_role || ').';
  END help_reply;

  FUNCTION call_model (p_prompt CLOB, p_json_mode BOOLEAN DEFAULT FALSE) RETURN CLOB IS
    l_request  JSON_OBJECT_T := JSON_OBJECT_T();
    l_options  JSON_OBJECT_T := JSON_OBJECT_T();
    l_body     BLOB;
    l_req      UTL_HTTP.req;
    l_resp     UTL_HTTP.resp;
    l_buffer   VARCHAR2(32767);
    l_raw      CLOB;
    l_offset   INTEGER := 1;
    l_dest     INTEGER := 1;
    l_src      INTEGER := 1;
    l_ctx      INTEGER := DBMS_LOB.DEFAULT_LANG_CTX;
    l_warning  INTEGER;
    l_chunk    RAW(32767);
    l_amount   INTEGER;
  BEGIN
    -- the request body as JSON built by JSON_OBJECT_T: quotes and new lines in the prompt are
    -- escaped correctly (a hand-built string would break on the first " in a question)
    l_request.put('model', c_model);
    l_request.put('prompt', p_prompt);
    l_request.put('stream', FALSE);
    IF p_json_mode THEN
      l_request.put('format', 'json');
    END IF;
    l_options.put('temperature', 0);           -- the same question gives the same answer
    l_options.put('num_ctx', 8192);            -- room for a 30-district table (default 2048)
    l_request.put('options', l_options);

    -- UTF-8 bytes: Content-Length counts BYTES, and district names or questions may hold accents
    DBMS_LOB.CREATETEMPORARY(l_body, TRUE);
    DBMS_LOB.CONVERTTOBLOB(l_body, l_request.to_clob, DBMS_LOB.LOBMAXSIZE, l_dest, l_src,
                           NLS_CHARSET_ID('AL32UTF8'), l_ctx, l_warning);

    UTL_HTTP.SET_TRANSFER_TIMEOUT(180);
    l_req := UTL_HTTP.BEGIN_REQUEST(c_url, 'POST', 'HTTP/1.1');
    UTL_HTTP.SET_HEADER(l_req, 'Content-Type', 'application/json; charset=utf-8');
    UTL_HTTP.SET_HEADER(l_req, 'Content-Length', DBMS_LOB.GETLENGTH(l_body));
    LOOP
      l_amount := 32767;
      EXIT WHEN l_offset > DBMS_LOB.GETLENGTH(l_body);
      DBMS_LOB.READ(l_body, l_amount, l_offset, l_chunk);
      UTL_HTTP.WRITE_RAW(l_req, l_chunk);
      l_offset := l_offset + l_amount;
    END LOOP;
    DBMS_LOB.FREETEMPORARY(l_body);

    l_resp := UTL_HTTP.GET_RESPONSE(l_req);
    UTL_HTTP.SET_BODY_CHARSET(l_resp, 'UTF-8');
    DBMS_LOB.CREATETEMPORARY(l_raw, TRUE);
    BEGIN
      LOOP
        UTL_HTTP.READ_TEXT(l_resp, l_buffer, 32767);
        DBMS_LOB.WRITEAPPEND(l_raw, LENGTH(l_buffer), l_buffer);
      END LOOP;
    EXCEPTION
      WHEN UTL_HTTP.END_OF_BODY THEN
        UTL_HTTP.END_RESPONSE(l_resp);
    END;
    IF l_resp.status_code <> 200 THEN
      urugo.pkg_errors.raise_error(urugo.pkg_errors.c_ai_unavailable,
        'HTTP ' || l_resp.status_code || ': ' || DBMS_LOB.SUBSTR(l_raw, 200, 1));
    END IF;
    RETURN JSON_OBJECT_T.PARSE(l_raw).get_clob('response');
  EXCEPTION
    WHEN UTL_HTTP.REQUEST_FAILED OR UTL_HTTP.TRANSFER_TIMEOUT THEN
      urugo.pkg_errors.raise_error(urugo.pkg_errors.c_ai_unavailable,
        'is Ollama running on localhost:11434? ' || SUBSTR(UTL_HTTP.GET_DETAILED_SQLERRM, 1, 150));
  END call_model;

  ----------------------------------------------------------------------------------------
  FUNCTION ask (p_question VARCHAR2) RETURN CLOB IS
    l_question  VARCHAR2(1000) := TRIM(p_question);
    l_prompt    CLOB;
    l_pid_class NUMBER;
    l_pid_ans   NUMBER;
    l_reply     CLOB;
    l_area      VARCHAR2(40);
    l_route     JSON_OBJECT_T;
    l_names     JSON_ARRAY_T;
    l_districts VARCHAR2(1000);
    l_sort_by   VARCHAR2(40);
    l_order     VARCHAR2(10);
    l_facts     CLOB;
    l_answer    CLOB;
  BEGIN
    IF l_question IS NULL OR LENGTH(p_question) > 1000 THEN
      urugo.pkg_errors.raise_error(urugo.pkg_errors.c_ai_bad_question, 'a question of 1 to 1000 characters');
    END IF;

    -- 1. CLASSIFY (get_prompt also checks the login, the status and the role)
    urugo.pkg_ask_data.get_prompt('CLASSIFY', l_prompt, l_pid_class);

    -- 0. HELP (after get_prompt, so the login and role are already checked): no model call;
    --    logged with area HELP and no prompt, because no prompt was used
    IF REGEXP_LIKE(l_question, c_help_words, 'i') AND NOT REGEXP_LIKE(l_question, c_data_words, 'i') THEN
      l_answer := help_reply;
      urugo.pkg_ask_data.log_question(l_question, 'HELP', NULL, l_answer, NULL, 'N');
      RETURN l_answer;
    END IF;

    l_prompt := REPLACE(l_prompt, '{QUESTION}', l_question);
    l_reply  := call_model(l_prompt, p_json_mode => TRUE);
    BEGIN
      l_route := JSON_OBJECT_T.PARSE(l_reply);
      l_area  := UPPER(TRIM(SUBSTR(l_route.get_string('area'), 1, 40)));
      -- the narrowing fields are optional: a missing or odd one just means "all rows"
      IF l_route.has('districts') AND l_route.get('districts').is_array THEN
        l_names := l_route.get_array('districts');
        FOR i IN 0 .. LEAST(l_names.get_size, 30) - 1 LOOP
          l_districts := SUBSTR(l_districts || CASE WHEN i > 0 THEN ',' END
                                || SUBSTR(l_names.get_string(i), 1, 30), 1, 1000);
        END LOOP;
      END IF;
      l_sort_by := SUBSTR(l_route.get_string('sort_by'), 1, 40);
      l_order   := SUBSTR(l_route.get_string('order'), 1, 10);
    EXCEPTION
      WHEN OTHERS THEN
        l_area := NVL(l_area, 'NONE');        -- not the JSON we asked for: treat as no area
    END;

    IF l_area IS NULL OR INSTR(',' || urugo.pkg_ask_data.c_areas || ',', ',' || l_area || ',') = 0 THEN
      urugo.pkg_ask_data.log_question(l_question, NVL(l_area, 'NONE'), NULL, c_refusal, l_pid_class, 'Y');
      RETURN c_refusal;
    END IF;

    -- 2. FACTS, read now; a role that may not see this area is refused here
    BEGIN
      l_facts := urugo.pkg_ask_data.facts(l_area, l_districts, l_sort_by, l_order);
    EXCEPTION
      WHEN OTHERS THEN
        IF SQLCODE = urugo.pkg_errors.c_not_authorised THEN
          l_answer := 'Your role cannot see ' || l_area || ' data, so UHIS cannot answer this for you.';
          urugo.pkg_ask_data.log_question(l_question, l_area, NULL, l_answer, l_pid_class, 'Y');
          RETURN l_answer;
        END IF;
        RAISE;
    END;

    -- 3. ANSWER from the facts only
    urugo.pkg_ask_data.get_prompt('ANSWER', l_prompt, l_pid_ans);
    l_prompt := REPLACE(REPLACE(l_prompt, '{FACTS}', l_facts), '{QUESTION}', l_question);
    l_answer := TRIM(call_model(l_prompt, p_json_mode => FALSE));
    urugo.pkg_ask_data.log_question(l_question, l_area, l_facts, l_answer, l_pid_ans, 'N');
    RETURN l_answer;
  EXCEPTION
    WHEN OTHERS THEN
      IF SQLCODE = urugo.pkg_errors.c_ai_unavailable THEN
        BEGIN                                 -- keep a trace of the failed question too
          urugo.pkg_ask_data.log_question(l_question, l_area, l_facts, 'ERROR: ' || SQLERRM, l_pid_class, 'Y');
        EXCEPTION
          WHEN OTHERS THEN NULL;
        END;
      END IF;
      RAISE;
  END ask;

  PROCEDURE warm_up IS
    l_reply CLOB;
  BEGIN
    l_reply := call_model('Reply with the word OK.');
    DBMS_OUTPUT.PUT_LINE('Model ' || c_model || ' is loaded: ' || DBMS_LOB.SUBSTR(l_reply, 40, 1));
  END warm_up;

END pkg_ask;
/
SHOW ERRORS PACKAGE BODY pkg_ask
