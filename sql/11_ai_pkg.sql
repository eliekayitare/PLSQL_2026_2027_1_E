SET DEFINE OFF
-- =====================================================================
-- File    : 11_ai_pkg.sql
-- Purpose : "Ask your system" INSIDE Oracle / SQL Developer.
--           PL/SQL calls the FREE LOCAL model Ollama (qwen2.5:3b) with UTL_HTTP.
--   Step 1  role + status checked (action ASK_SYSTEM)
--   Step 2  requests to change data are refused (the AI is read-only)
--   Step 3  the model only CLASSIFIES the question (type + crop + district) as JSON
--   Step 4  PL/SQL maps the names onto real values and runs a FIXED cursor on a
--           VIEW (bind variables, SELECT only) -> a few lines of facts
--   Step 5  the model writes the answer from those facts ONLY
--           The facts are printed too, so the answer can be checked.
-- Needs   : Ollama running + sql/00_optional_sys_setup.sql run once as SYS
--           (network permission for UTL_HTTP to localhost:11434).
-- Usage   : EXEC agri_ui_pkg.ask_ai(2, 'Which district grows the most Irish potato?')
-- =====================================================================
CREATE OR REPLACE PACKAGE agri_ai_pkg AS
    e_ai_unavailable EXCEPTION;  PRAGMA EXCEPTION_INIT(e_ai_unavailable, -20050);
    c_url   CONSTANT VARCHAR2(100) := 'http://localhost:11434/api/generate';
    c_model CONSTANT VARCHAR2(30)  := 'qwen2.5:3b';

    -- the question types the assistant understands
    c_types CONSTANT VARCHAR2(1000) :=
        'top_crops_in_district (biggest crops of ONE district), top_districts_for_crop (districts producing most of ONE crop), '
     || 'production_trend (how a crop changed 2021-2025), highest_loss_districts (districts with highest post-harvest loss), '
     || 'loss_by_crop (crops losing the biggest % after harvest), fertilizer_effect (does fertilizer raise yield), '
     || 'sold_stored_lost (share of harvest sold/stored/lost per year), lowest_yield_districts (districts with lowest yields), '
     || 'forecast (2026 predictions / expected drops), open_alerts (current warnings), other';

    FUNCTION resolve_crop(p_text IN VARCHAR2) RETURN VARCHAR2;
    FUNCTION resolve_district(p_text IN VARCHAR2) RETURN VARCHAR2;
    -- facts read ONLY from the views (public so they can be tested in SQL)
    FUNCTION facts_for(p_type IN VARCHAR2, p_crop IN VARCHAR2, p_district IN VARCHAR2, p_year IN NUMBER) RETURN VARCHAR2;
    FUNCTION request_body(p_prompt IN VARCHAR2, p_json IN BOOLEAN DEFAULT FALSE) RETURN VARCHAR2;
    PROCEDURE ask(p_user_id IN NUMBER, p_question IN VARCHAR2);
END agri_ai_pkg;
/

CREATE OR REPLACE PACKAGE BODY agri_ai_pkg AS

    -- ---------------------------------------------------------------- names
    FUNCTION resolve_crop(p_text IN VARCHAR2) RETURN VARCHAR2 IS
        v_t VARCHAR2(200) := UPPER(TRIM(p_text));
        v_name crops.crop_name%TYPE;
    BEGIN
        IF v_t IS NULL OR v_t IN ('NULL', 'NONE', 'ANY', 'ALL') THEN RETURN NULL; END IF;
        -- everyday words for a crop group -> the main NISR crop of the group
        v_t := CASE RTRIM(v_t, 'S') WHEN 'BEAN' THEN 'BUSH BEAN' WHEN 'POTATO' THEN 'IRISH POTATO'
                                    WHEN 'POTATOE' THEN 'IRISH POTATO' WHEN 'RICE' THEN 'PADDY RICE'
                                    WHEN 'BANANA' THEN 'COOKING BANANA' ELSE v_t END;
        -- exact name or known spelling, then the closest name (UTL_MATCH)
        SELECT MAX(crop_name) KEEP (DENSE_RANK FIRST ORDER BY score DESC) INTO v_name
          FROM (SELECT c.crop_name, 100 AS score FROM crops c
                 WHERE UPPER(c.crop_name) IN (v_t, RTRIM(v_t, 'S'))
                UNION ALL
                SELECT c.crop_name, 99 FROM crop_aliases a JOIN crops c ON c.crop_id = a.crop_id
                 WHERE a.alias_name IN (v_t, RTRIM(v_t, 'S'))
                UNION ALL
                SELECT c.crop_name, UTL_MATCH.jaro_winkler_similarity(UPPER(c.crop_name), v_t) FROM crops c)
         WHERE score >= 88;
        RETURN NVL(v_name, '?' || p_text);          -- '?' = not a crop of this database
    END resolve_crop;

    FUNCTION resolve_district(p_text IN VARCHAR2) RETURN VARCHAR2 IS
        v_t VARCHAR2(200) := UPPER(TRIM(p_text));
        v_name districts.district_name%TYPE;
    BEGIN
        IF v_t IS NULL OR v_t IN ('NULL', 'NONE', 'ANY', 'ALL') THEN RETURN NULL; END IF;
        SELECT MAX(district_name) KEEP (DENSE_RANK FIRST ORDER BY UTL_MATCH.jaro_winkler_similarity(UPPER(district_name), v_t) DESC)
          INTO v_name FROM districts
         WHERE UTL_MATCH.jaro_winkler_similarity(UPPER(district_name), REPLACE(v_t, ' DISTRICT')) >= 88;
        RETURN NVL(v_name, '?' || p_text);
    END resolve_district;

    -- ---------------------------------------------------------------- facts from views (cursors)
    FUNCTION facts_for(p_type IN VARCHAR2, p_crop IN VARCHAR2, p_district IN VARCHAR2, p_year IN NUMBER) RETURN VARCHAR2 IS
        v VARCHAR2(4000);
        PROCEDURE add(p IN VARCHAR2) IS BEGIN v := v || p || CHR(10); END add;
    BEGIN
        CASE p_type
        WHEN 'top_crops_in_district' THEN
            add('Biggest crops of ' || p_district || ' in ' || p_year || ' (A+B+C seasons):');
            FOR r IN (SELECT crop_rank, crop_name, annual_production_mt FROM v_q1_top_crops_by_district
                       WHERE district_name = p_district AND survey_year = p_year AND crop_rank <= 5 ORDER BY crop_rank) LOOP
                add(r.crop_rank || '. ' || r.crop_name || ': ' || ROUND(r.annual_production_mt) || ' MT');
            END LOOP;
        WHEN 'top_districts_for_crop' THEN
            add('Districts producing the most ' || p_crop || ' in ' || p_year || ':');
            FOR r IN (SELECT district_name, annual_production_mt FROM v_q1_top_crops_by_district
                       WHERE crop_name = p_crop AND survey_year = p_year
                       ORDER BY annual_production_mt DESC FETCH FIRST 5 ROWS ONLY) LOOP
                add('- ' || r.district_name || ': ' || ROUND(r.annual_production_mt) || ' MT');
            END LOOP;
        WHEN 'production_trend' THEN
            add('National ' || p_crop || CASE WHEN p_district IS NOT NULL THEN ' in ' || p_district END || ' by year:');
            FOR r IN (SELECT survey_year, ROUND(SUM(production_mt)) mt,
                             ROUND(SUM(production_mt) * 1000 / NULLIF(SUM(harvested_area_ha), 0)) y
                        FROM v_crop_stats WHERE crop_name = p_crop AND (p_district IS NULL OR district_name = p_district)
                       GROUP BY survey_year ORDER BY survey_year) LOOP
                add('- ' || r.survey_year || ': ' || r.mt || ' MT, yield ' || r.y || ' kg/ha');
            END LOOP;
        WHEN 'highest_loss_districts' THEN
            add('Districts with the highest estimated post-harvest loss rate in ' || p_year || ':');
            FOR r IN (SELECT district_name, est_loss_rate_pct, est_loss_mt FROM v_q2_district_loss_rates
                       WHERE survey_year = p_year ORDER BY loss_rank FETCH FIRST 5 ROWS ONLY) LOOP
                add('- ' || r.district_name || ': ' || r.est_loss_rate_pct || '% (' || ROUND(r.est_loss_mt) || ' MT lost)');
            END LOOP;
        WHEN 'loss_by_crop' THEN
            add('Share of the harvest lost after harvest, by crop, ' || p_year || ':');
            FOR r IN (SELECT crop_name, ROUND(AVG(loss_pct), 2) l FROM v_q2_loss_by_crop
                       WHERE survey_year = p_year GROUP BY crop_name ORDER BY 2 DESC FETCH FIRST 5 ROWS ONLY) LOOP
                add('- ' || r.crop_name || ': ' || r.l || '% lost');
            END LOOP;
        WHEN 'fertilizer_effect' THEN
            add('Yield where >=50% of farmers use inorganic fertilizer vs where <20% do (2021-2025):');
            FOR r IN (SELECT crop_name, season_code, corr_inorganic_yield, avg_yield_high_fert, avg_yield_low_fert
                        FROM v_q3_fert_yield_correlation WHERE (p_crop IS NULL OR crop_name = p_crop)
                       ORDER BY corr_inorganic_yield DESC FETCH FIRST 6 ROWS ONLY) LOOP
                add('- ' || r.crop_name || ' season ' || r.season_code || ': ' || NVL(TO_CHAR(r.avg_yield_high_fert), '-')
                    || ' vs ' || NVL(TO_CHAR(r.avg_yield_low_fert), '-') || ' kg/ha, correlation ' || r.corr_inorganic_yield);
            END LOOP;
        WHEN 'sold_stored_lost' THEN
            add('Use of the national harvest by year:');
            FOR r IN (SELECT * FROM v_q4_use_summary ORDER BY survey_year) LOOP
                add('- ' || r.survey_year || ': sold ' || r.sold_share_pct || '%, stored ' || r.stored_share_pct
                    || '%, lost ' || r.lost_share_pct || '%');
            END LOOP;
        WHEN 'lowest_yield_districts' THEN
            add('Districts with the lowest yields in ' || p_year || ' (yield index, 100 = national average):');
            FOR r IN (SELECT district_name, avg_yield_index FROM v_q5_district_yield_index
                       WHERE survey_year = p_year ORDER BY lowest_rank FETCH FIRST 5 ROWS ONLY) LOOP
                add('- ' || r.district_name || ': ' || r.avg_yield_index);
            END LOOP;
        WHEN 'forecast' THEN
            add('2026 forecasts with the biggest change vs 2025:');
            FOR r IN (SELECT district_name, crop_name, season_code, last_actual_mt, chosen_forecast_mt, chosen_method, change_pct
                        FROM v_forecasts WHERE (p_crop IS NULL OR crop_name = p_crop)
                         AND (p_district IS NULL OR district_name = p_district)
                       ORDER BY change_pct FETCH FIRST 5 ROWS ONLY) LOOP
                add('- ' || r.district_name || ' ' || r.crop_name || ' season ' || r.season_code || ': '
                    || ROUND(r.last_actual_mt) || ' MT in 2025 -> ' || ROUND(r.chosen_forecast_mt) || ' MT in 2026 ('
                    || r.change_pct || '%, ' || r.chosen_method || ')');
            END LOOP;
        WHEN 'open_alerts' THEN
            add('Open alerts:');
            FOR r IN (SELECT alert_type, message FROM v_alerts WHERE alert_status = 'OPEN'
                         AND (p_district IS NULL OR district_name = p_district)
                       ORDER BY CASE alert_type WHEN 'LOSS_RATE' THEN 0 ELSE 1 END, alert_id DESC
                       FETCH FIRST 5 ROWS ONLY) LOOP
                add('- ' || r.alert_type || ': ' || SUBSTR(r.message, 1, 150));
            END LOOP;
        ELSE NULL;
        END CASE;
        RETURN v;
    END facts_for;

    -- ---------------------------------------------------------------- Ollama call
    FUNCTION request_body(p_prompt IN VARCHAR2, p_json IN BOOLEAN DEFAULT FALSE) RETURN VARCHAR2 IS
        v_body VARCHAR2(32767);
    BEGIN
        IF p_json THEN
            SELECT JSON_OBJECT('model' VALUE c_model, 'prompt' VALUE p_prompt, 'stream' VALUE 'false' FORMAT JSON,
                               'format' VALUE 'json', 'options' VALUE JSON_OBJECT('temperature' VALUE 0)
                               RETURNING VARCHAR2(32767)) INTO v_body FROM dual;
        ELSE
            SELECT JSON_OBJECT('model' VALUE c_model, 'prompt' VALUE p_prompt, 'stream' VALUE 'false' FORMAT JSON,
                               'options' VALUE JSON_OBJECT('temperature' VALUE 0)
                               RETURNING VARCHAR2(32767)) INTO v_body FROM dual;
        END IF;
        RETURN v_body;
    END request_body;

    FUNCTION ollama(p_prompt IN VARCHAR2, p_json IN BOOLEAN DEFAULT FALSE) RETURN VARCHAR2 IS
        v_req  UTL_HTTP.req;
        v_resp UTL_HTTP.resp;
        v_body VARCHAR2(32767) := request_body(p_prompt, p_json);
        v_buf  VARCHAR2(32767);
        v_out  CLOB;
    BEGIN
        UTL_HTTP.set_transfer_timeout(300);
        v_req := UTL_HTTP.begin_request(c_url, 'POST', 'HTTP/1.1');
        UTL_HTTP.set_body_charset(v_req, 'UTF-8');
        UTL_HTTP.set_header(v_req, 'Content-Type', 'application/json');
        UTL_HTTP.set_header(v_req, 'Content-Length', LENGTHB(CONVERT(v_body, 'AL32UTF8')));
        UTL_HTTP.write_text(v_req, v_body);
        v_resp := UTL_HTTP.get_response(v_req);
        BEGIN
            LOOP
                UTL_HTTP.read_text(v_resp, v_buf, 32767);
                v_out := v_out || v_buf;
            END LOOP;
        EXCEPTION WHEN UTL_HTTP.end_of_body THEN
            UTL_HTTP.end_response(v_resp);
        END;
        RETURN JSON_VALUE(v_out, '$.response' RETURNING VARCHAR2(4000));
    EXCEPTION
        WHEN OTHERS THEN
            RAISE_APPLICATION_ERROR(-20050, 'AI assistant unavailable: Ollama could not be reached from the database ('
                || SUBSTR(SQLERRM, 1, 120) || '). Start Ollama and run sql/00_optional_sys_setup.sql once as SYS.');
    END ollama;

    -- ---------------------------------------------------------------- main entry
    PROCEDURE ask(p_user_id IN NUMBER, p_question IN VARCHAR2) IS
        v_class    VARCHAR2(4000);
        v_type     VARCHAR2(40);
        v_crop     VARCHAR2(200);
        v_district VARCHAR2(200);
        v_year     NUMBER;
        v_facts    VARCHAR2(4000);
        v_answer   VARCHAR2(4000);
    BEGIN
        agri_security_pkg.verify_access(p_user_id, 'ASK_SYSTEM');
        agri_security_pkg.log_event(p_user_id, 'AI_ASSISTANT', NULL, 'ASK_SYSTEM', SUBSTR(p_question, 1, 900));
        DBMS_OUTPUT.PUT_LINE('QUESTION : ' || p_question);

        -- the assistant never changes data
        IF REGEXP_LIKE(p_question, '^[^a-z]*(please +|can you +|could you +)?(delete|remove|drop|erase|clear|update|change|'
                       || 'modify|edit|insert|add|create|register|record|close|approve|verify|reject|set|reset|truncate|grant|revoke)([^a-z]|$)', 'i') THEN
            DBMS_OUTPUT.PUT_LINE('ANSWER   : I am a read-only assistant: I can answer questions but I cannot change any data.');
            RETURN;
        END IF;

        -- year from the question text (default 2025)
        v_year := NVL(TO_NUMBER(REGEXP_SUBSTR(p_question, '(19|20)[0-9]{2}')), 2025);
        IF v_year NOT BETWEEN 2021 AND 2026 THEN
            DBMS_OUTPUT.PUT_LINE('ANSWER   : The database only has NISR survey data for 2021-2025 (forecasts for 2026), '
                || 'so there is no data for ' || v_year || '.');
            RETURN;
        END IF;

        -- 1. the model only classifies the question
        v_class := ollama('Classify this question about Rwandan agriculture data. Types: ' || c_types || '. '
                       || 'Reply ONLY with JSON {"type": ..., "crop": crop name or null, "district": Rwandan district or null}. '
                       || 'Copy crop and district words from the question; use null when not named.' || CHR(10)
                       || 'QUESTION: ' || p_question, TRUE);
        v_type     := JSON_VALUE(v_class, '$.type');
        v_crop     := resolve_crop(JSON_VALUE(v_class, '$.crop'));
        v_district := resolve_district(JSON_VALUE(v_class, '$.district'));

        -- an unknown name the user did not actually type (model filler) is ignored
        IF v_crop LIKE '?%' AND INSTR(UPPER(p_question), UPPER(SUBSTR(v_crop, 2))) = 0 THEN v_crop := NULL; END IF;
        IF v_district LIKE '?%' AND INSTR(UPPER(p_question), UPPER(SUBSTR(v_district, 2))) = 0 THEN v_district := NULL; END IF;
        IF v_crop LIKE '?%' OR v_district LIKE '?%' THEN
            DBMS_OUTPUT.PUT_LINE('ANSWER   : "' || SUBSTR(NVL(CASE WHEN v_crop LIKE '?%' THEN v_crop END, v_district), 2)
                || '" is not a crop or district in this database, so this is not in the data.');
            RETURN;
        END IF;
        IF v_year = 2026 AND v_type <> 'forecast' THEN
            DBMS_OUTPUT.PUT_LINE('ANSWER   : The database only has NISR survey data for 2021-2025 (forecasts for 2026), '
                || 'so there is no data for ' || v_year || '.');
            RETURN;
        END IF;
        -- a type that needs a crop / district falls back when none was named
        IF (v_type IN ('top_districts_for_crop', 'production_trend') AND v_crop IS NULL)
           OR (v_type = 'top_crops_in_district' AND v_district IS NULL) THEN
            v_type := 'other';
        END IF;

        -- 2. facts from the views only
        v_facts := facts_for(v_type, v_crop, v_district, v_year);
        IF v_facts IS NULL OR INSTR(v_facts, CHR(10)) = INSTR(v_facts, CHR(10), -1) THEN
            DBMS_OUTPUT.PUT_LINE('ANSWER   : This is not in the data (I can answer about top crops, losses, fertilizer, '
                || 'sold/stored/lost, lowest yields, forecasts and alerts for 2021-2025).');
            RETURN;
        END IF;

        -- 3. the model answers from those facts only
        v_answer := ollama('Answer the question using ONLY these facts. Never add numbers or causes that are not in the facts. '
                        || 'Mention units. At most 3 sentences.' || CHR(10) || 'FACTS:' || CHR(10) || v_facts
                        || 'QUESTION: ' || p_question);
        DBMS_OUTPUT.PUT_LINE('FACTS (from views):');
        DBMS_OUTPUT.PUT_LINE(v_facts);
        DBMS_OUTPUT.PUT_LINE('ANSWER   : ' || v_answer);
        DBMS_OUTPUT.PUT_LINE('(model ' || c_model || ' on this PC; facts read only from the V_Q* views)');
    END ask;

END agri_ai_pkg;
/
SHOW ERRORS
PROMPT === 11_ai_pkg.sql completed ===
