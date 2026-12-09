-- PKG_UHIS_CLI (schema URUGO_API, phase 7): Option B, the submitted interface.
-- The whole system from SQL Developer or SQL*Plus, one procedure per user action:
--     SET SERVEROUTPUT ON SIZE UNLIMITED
--     EXEC pkg_uhis_cli.help
--     EXEC pkg_uhis_cli.login('bonny', '...')
--     EXEC pkg_uhis_cli.district_need
--
-- No business logic: actions call PKG_UHIS_API, reads print the API's cursors.
-- ONE generic printer (show) prints ANY cursor: DBMS_SQL.TO_CURSOR_NUMBER turns the cursor
-- into a DBMS_SQL cursor, DESCRIBE_COLUMNS2 gives the column names and types, so the same
-- procedure prints all reports: names as headers, numbers right-aligned with separators.
--
-- Errors: each procedure catches the error and prints "ERROR -20106: <the rule's message>"
-- without re-raising. This is the interface: its job is to tell the user what went wrong,
-- and a demo script keeps going. (PKG_UHIS_API, used by Electron, does raise.)

CREATE OR REPLACE PACKAGE pkg_uhis_cli AS
  PROCEDURE help;                                   -- the commands, for the role logged in

  PROCEDURE login  (p_username VARCHAR2, p_password VARCHAR2);
  PROCEDURE logout;
  PROCEDURE whoami;
  PROCEDURE change_password (p_old_password VARCHAR2, p_new_password VARCHAR2);

  PROCEDURE district_need;                          -- Q1
  PROCEDURE run_assessment;

  PROCEDURE scenarios;                              -- Q2
  PROCEDURE create_scenario (p_name VARCHAR2, p_budget NUMBER,
                             p_share_health NUMBER, p_share_education NUMBER, p_share_water NUMBER,
                             p_weight_poor NUMBER DEFAULT 0.4, p_weight_health NUMBER DEFAULT 0.3,
                             p_weight_water NUMBER DEFAULT 0.3);
  PROCEDURE update_scenario (p_scenario_id NUMBER, p_budget NUMBER,
                             p_share_health NUMBER, p_share_education NUMBER, p_share_water NUMBER,
                             p_weight_poor NUMBER DEFAULT 0.4, p_weight_health NUMBER DEFAULT 0.3,
                             p_weight_water NUMBER DEFAULT 0.3);
  PROCEDURE allocate        (p_scenario_id NUMBER);
  PROCEDURE submit          (p_scenario_id NUMBER);
  PROCEDURE approve         (p_scenario_id NUMBER);
  PROCEDURE reject          (p_scenario_id NUMBER, p_reason VARCHAR2);
  PROCEDURE new_version     (p_scenario_id NUMBER);
  PROCEDURE show_allocation (p_scenario_id NUMBER);
  PROCEDURE compare         (p_scenario_1 NUMBER, p_scenario_2 NUMBER, p_scenario_3 NUMBER DEFAULT NULL);

  PROCEDURE mutuelle    (p_q1 NUMBER DEFAULT NULL, p_q2 NUMBER DEFAULT NULL, p_q3 NUMBER DEFAULT NULL,
                         p_q4 NUMBER DEFAULT NULL, p_q5 NUMBER DEFAULT NULL,
                         p_max_subsidy NUMBER DEFAULT NULL);                          -- Q3
  PROCEDURE connections (p_budget NUMBER, p_service VARCHAR2 DEFAULT 'BOTH');        -- Q4
  PROCEDURE support;                                                                 -- Q5

  PROCEDURE run_forecast;                           -- prediction
  PROCEDURE backtest;
  PROCEDURE forecast;
  PROCEDURE alerts;

  PROCEDURE ask (p_question VARCHAR2);              -- Ask UHIS (phase 8)
  PROCEDURE warm_up;
  PROCEDURE ai_log (p_rows NUMBER DEFAULT 20);

  PROCEDURE load_report;                            -- administration and audit
  PROCEDURE rejected    (p_run_id NUMBER DEFAULT NULL);
  PROCEDURE audit_log   (p_rows NUMBER DEFAULT 30);
  PROCEDURE users;
  PROCEDURE create_user (p_username VARCHAR2, p_password VARCHAR2, p_full_name VARCHAR2,
                         p_role VARCHAR2, p_district_code NUMBER DEFAULT NULL);
  PROCEDURE set_status  (p_username VARCHAR2, p_status VARCHAR2);
  PROCEDURE reset_password (p_username VARCHAR2, p_new_password VARCHAR2);
  PROCEDURE delete_user (p_username VARCHAR2);

  -- Prints any open cursor as a table (public: Electron does not need it, a viva might).
  PROCEDURE show (p_cursor SYS_REFCURSOR, p_title VARCHAR2);
END pkg_uhis_cli;
/
SHOW ERRORS PACKAGE pkg_uhis_cli

CREATE OR REPLACE PACKAGE BODY pkg_uhis_cli AS

  c_max_width CONSTANT PLS_INTEGER := 100;          -- longer cell texts are cut

  ---------------------------------------------------------------------------- helpers
  PROCEDURE say (p_text VARCHAR2) IS
  BEGIN
    DBMS_OUTPUT.PUT_LINE(p_text);
  END say;

  PROCEDURE report_error (p_code NUMBER, p_message VARCHAR2) IS
  BEGIN
    say('ERROR ' || p_code || ': ' || pkg_uhis_api.error_text(p_message));
  END report_error;

  -- 12345678 -> 12,345,678 ; 0.3 -> 0.3 ; NULL stays empty
  FUNCTION fmt (p_value NUMBER) RETURN VARCHAR2 IS
  BEGIN
    IF p_value IS NULL THEN
      RETURN NULL;
    ELSIF p_value = TRUNC(p_value) THEN
      RETURN TO_CHAR(p_value, 'FM999G999G999G999G990');
    END IF;
    RETURN RTRIM(RTRIM(TO_CHAR(p_value, 'FM999G999G999G999G990D0000'), '0'), '.,');
  END fmt;

  PROCEDURE show (p_cursor SYS_REFCURSOR, p_title VARCHAR2) IS
    TYPE t_texts IS TABLE OF VARCHAR2(4000) INDEX BY PLS_INTEGER;
    TYPE t_ints  IS TABLE OF PLS_INTEGER   INDEX BY PLS_INTEGER;
    l_ref    SYS_REFCURSOR := p_cursor;
    l_cur    INTEGER;
    l_ncols  INTEGER;
    l_desc   DBMS_SQL.DESC_TAB2;
    l_number NUMBER;
    l_text   VARCHAR2(4000);
    l_cells  t_texts;                     -- cell (row r, column j) at (r - 1) * l_ncols + j
    l_width  t_ints;
    l_is_num t_ints;
    l_rows   PLS_INTEGER := 0;
    l_line   VARCHAR2(32767);
  BEGIN
    l_cur := DBMS_SQL.TO_CURSOR_NUMBER(l_ref);
    DBMS_SQL.DESCRIBE_COLUMNS2(l_cur, l_ncols, l_desc);
    FOR j IN 1 .. l_ncols LOOP
      -- type 2 = NUMBER (100, 101 = BINARY_FLOAT, BINARY_DOUBLE); everything else as text
      l_is_num(j) := CASE WHEN l_desc(j).col_type IN (2, 100, 101) THEN 1 ELSE 0 END;
      IF l_is_num(j) = 1 THEN
        DBMS_SQL.DEFINE_COLUMN(l_cur, j, l_number);
      ELSE
        DBMS_SQL.DEFINE_COLUMN(l_cur, j, l_text, 4000);
      END IF;
      l_width(j) := LENGTH(l_desc(j).col_name);
    END LOOP;

    -- read every row first: the column widths are known only at the end
    WHILE DBMS_SQL.FETCH_ROWS(l_cur) > 0 LOOP
      l_rows := l_rows + 1;
      FOR j IN 1 .. l_ncols LOOP
        IF l_is_num(j) = 1 THEN
          DBMS_SQL.COLUMN_VALUE(l_cur, j, l_number);
          l_text := fmt(l_number);
        ELSE
          DBMS_SQL.COLUMN_VALUE(l_cur, j, l_text);
          l_text := SUBSTR(l_text, 1, c_max_width);
        END IF;
        l_cells((l_rows - 1) * l_ncols + j) := l_text;
        l_width(j) := GREATEST(l_width(j), NVL(LENGTH(l_text), 0));
      END LOOP;
    END LOOP;
    DBMS_SQL.CLOSE_CURSOR(l_cur);

    say(' ');
    say('== ' || p_title);
    IF l_rows = 0 THEN
      say('(no rows)');
      RETURN;
    END IF;
    l_line := NULL;
    FOR j IN 1 .. l_ncols LOOP
      l_line := l_line || CASE WHEN l_is_num(j) = 1 THEN LPAD(LOWER(l_desc(j).col_name), l_width(j))
                                                     ELSE RPAD(LOWER(l_desc(j).col_name), l_width(j)) END || '  ';
    END LOOP;
    say(RTRIM(l_line));
    l_line := NULL;
    FOR j IN 1 .. l_ncols LOOP
      l_line := l_line || RPAD('-', l_width(j), '-') || '  ';
    END LOOP;
    say(RTRIM(l_line));
    FOR r IN 1 .. l_rows LOOP
      l_line := NULL;
      FOR j IN 1 .. l_ncols LOOP
        l_text := NVL(l_cells((r - 1) * l_ncols + j), ' ');
        l_line := l_line || CASE WHEN l_is_num(j) = 1 THEN LPAD(l_text, l_width(j))
                                                       ELSE RPAD(l_text, l_width(j)) END || '  ';
      END LOOP;
      say(RTRIM(l_line));
    END LOOP;
    say('(' || l_rows || ' rows)');
  EXCEPTION
    WHEN OTHERS THEN
      IF l_cur IS NOT NULL AND DBMS_SQL.IS_OPEN(l_cur) THEN
        DBMS_SQL.CLOSE_CURSOR(l_cur);
      END IF;
      RAISE;                                        -- the calling command reports it
  END show;

  ---------------------------------------------------------------------------- session
  PROCEDURE help IS
    l_role VARCHAR2(20) := pkg_uhis_api.current_role;
  BEGIN
    say('UHIS - Option B. Logged in: ' || NVL(pkg_uhis_api.current_username || ' (' || l_role || ')', 'nobody'));
    say('  login(user, password)  logout  whoami  change_password(old, new)');
    say('  ask(''your question'')  warm_up                                                   (all roles, after login)');
    IF l_role IS NULL THEN
      say('Log in first; every command checks your role.');
      RETURN;
    END IF;
    say('  district_need  support  backtest  forecast  alerts  show_allocation(id)       (all roles)');
    IF l_role IN ('ANALYST', 'BUDGET_OFFICER', 'ADMIN', 'AUDITOR') THEN
      say('  scenarios  compare(id1, id2 [, id3])');
    END IF;
    IF l_role IN ('ANALYST', 'BUDGET_OFFICER') THEN
      say('  mutuelle([q1..q5], [max_subsidy])  connections(budget, [''WATER''|''ELECTRICITY''|''BOTH''])');
    END IF;
    IF l_role = 'ANALYST' THEN
      say('  create_scenario(name, budget, sh_health, sh_education, sh_water [, w_poor, w_health, w_wash])');
      say('  update_scenario(id, ...)  allocate(id)  submit(id)  approve(id)  reject(id, reason)  new_version(id)');
    END IF;
    IF l_role IN ('ANALYST', 'ADMIN') THEN
      say('  run_assessment  run_forecast');
    END IF;
    IF l_role IN ('ADMIN', 'ANALYST', 'AUDITOR') THEN
      say('  load_report  rejected([run_id])');
    END IF;
    IF l_role IN ('ADMIN', 'AUDITOR') THEN
      say('  audit_log([rows])  users  ai_log([rows])');
    END IF;
    IF l_role = 'ADMIN' THEN
      say('  create_user(user, password, full_name, role [, district_code])  set_status(user, ''ACTIVE''|''INACTIVE'')');
      say('  reset_password(user, password)  delete_user(user)');
    END IF;
  END help;

  PROCEDURE login (p_username VARCHAR2, p_password VARCHAR2) IS
  BEGIN
    pkg_uhis_api.login(p_username, p_password);
    say('Logged in as ' || pkg_uhis_api.current_username || ' (' || pkg_uhis_api.current_role || ').');
  EXCEPTION WHEN OTHERS THEN report_error(SQLCODE, SQLERRM);
  END login;

  PROCEDURE logout IS
  BEGIN
    pkg_uhis_api.logout;
    say('Logged out.');
  EXCEPTION WHEN OTHERS THEN report_error(SQLCODE, SQLERRM);
  END logout;

  PROCEDURE whoami IS
  BEGIN
    say(NVL(pkg_uhis_api.current_username || ' (' || pkg_uhis_api.current_role || ')', 'Not logged in.'));
  END whoami;

  PROCEDURE change_password (p_old_password VARCHAR2, p_new_password VARCHAR2) IS
  BEGIN
    pkg_uhis_api.change_password(p_old_password, p_new_password);
    say('Password changed.');
  EXCEPTION WHEN OTHERS THEN report_error(SQLCODE, SQLERRM);
  END change_password;

  ---------------------------------------------------------------------------- Q1
  PROCEDURE district_need IS
  BEGIN
    show(pkg_uhis_api.district_need, 'District need (Q1): rank 1 = greatest need; % of people');
  EXCEPTION WHEN OTHERS THEN report_error(SQLCODE, SQLERRM);
  END district_need;

  PROCEDURE run_assessment IS
  BEGIN
    pkg_uhis_api.run_assessment;
  EXCEPTION WHEN OTHERS THEN report_error(SQLCODE, SQLERRM);
  END run_assessment;

  ---------------------------------------------------------------------------- Q2
  PROCEDURE scenarios IS
  BEGIN
    show(pkg_uhis_api.scenarios, 'Policy scenarios (shares of the budget, need weights)');
  EXCEPTION WHEN OTHERS THEN report_error(SQLCODE, SQLERRM);
  END scenarios;

  PROCEDURE create_scenario (p_name VARCHAR2, p_budget NUMBER,
                             p_share_health NUMBER, p_share_education NUMBER, p_share_water NUMBER,
                             p_weight_poor NUMBER DEFAULT 0.4, p_weight_health NUMBER DEFAULT 0.3,
                             p_weight_water NUMBER DEFAULT 0.3) IS
    l_id NUMBER;
  BEGIN
    pkg_uhis_api.create_scenario(p_name, p_budget, p_share_health, p_share_education, p_share_water,
                                 p_weight_poor, p_weight_health, p_weight_water, l_id);
    say('Scenario ' || l_id || ' created (DRAFT). Next: allocate(' || l_id || ').');
  EXCEPTION WHEN OTHERS THEN report_error(SQLCODE, SQLERRM);
  END create_scenario;

  PROCEDURE update_scenario (p_scenario_id NUMBER, p_budget NUMBER,
                             p_share_health NUMBER, p_share_education NUMBER, p_share_water NUMBER,
                             p_weight_poor NUMBER DEFAULT 0.4, p_weight_health NUMBER DEFAULT 0.3,
                             p_weight_water NUMBER DEFAULT 0.3) IS
  BEGIN
    pkg_uhis_api.update_scenario(p_scenario_id, p_budget, p_share_health, p_share_education, p_share_water,
                                 p_weight_poor, p_weight_health, p_weight_water);
    say('Scenario ' || p_scenario_id || ' changed; allocate it again.');
  EXCEPTION WHEN OTHERS THEN report_error(SQLCODE, SQLERRM);
  END update_scenario;

  PROCEDURE allocate (p_scenario_id NUMBER) IS
  BEGIN
    pkg_uhis_api.allocate(p_scenario_id);
    say('Scenario ' || p_scenario_id || ' allocated. See show_allocation(' || p_scenario_id || ').');
  EXCEPTION WHEN OTHERS THEN report_error(SQLCODE, SQLERRM);
  END allocate;

  PROCEDURE submit (p_scenario_id NUMBER) IS
  BEGIN
    pkg_uhis_api.submit(p_scenario_id);
    say('Scenario ' || p_scenario_id || ' SUBMITTED: another analyst must approve it.');
  EXCEPTION WHEN OTHERS THEN report_error(SQLCODE, SQLERRM);
  END submit;

  PROCEDURE approve (p_scenario_id NUMBER) IS
  BEGIN
    pkg_uhis_api.approve(p_scenario_id);
    say('Scenario ' || p_scenario_id || ' APPROVED and locked.');
  EXCEPTION WHEN OTHERS THEN report_error(SQLCODE, SQLERRM);
  END approve;

  PROCEDURE reject (p_scenario_id NUMBER, p_reason VARCHAR2) IS
  BEGIN
    pkg_uhis_api.reject(p_scenario_id, p_reason);
    say('Scenario ' || p_scenario_id || ' REJECTED.');
  EXCEPTION WHEN OTHERS THEN report_error(SQLCODE, SQLERRM);
  END reject;

  PROCEDURE new_version (p_scenario_id NUMBER) IS
    l_id NUMBER;
  BEGIN
    pkg_uhis_api.new_version(p_scenario_id, l_id);
    say('New version: scenario ' || l_id || ' (DRAFT, copy of ' || p_scenario_id || ').');
  EXCEPTION WHEN OTHERS THEN report_error(SQLCODE, SQLERRM);
  END new_version;

  PROCEDURE show_allocation (p_scenario_id NUMBER) IS
  BEGIN
    show(pkg_uhis_api.scenario_allocation(p_scenario_id),
         'Allocation of scenario ' || p_scenario_id || ' (RWF), largest first');
  EXCEPTION WHEN OTHERS THEN report_error(SQLCODE, SQLERRM);
  END show_allocation;

  PROCEDURE compare (p_scenario_1 NUMBER, p_scenario_2 NUMBER, p_scenario_3 NUMBER DEFAULT NULL) IS
  BEGIN
    show(pkg_uhis_api.compare_scenarios(p_scenario_1, p_scenario_2, p_scenario_3),
         'Compare: s1 = ' || p_scenario_1 || ', s2 = ' || p_scenario_2 ||
         CASE WHEN p_scenario_3 IS NOT NULL THEN ', s3 = ' || p_scenario_3 END ||
         ' (RWF per district; biggest gain of s2 first)');
  EXCEPTION WHEN OTHERS THEN report_error(SQLCODE, SQLERRM);
  END compare;

  ---------------------------------------------------------------------------- Q3 Q4 Q5
  PROCEDURE mutuelle (p_q1 NUMBER DEFAULT NULL, p_q2 NUMBER DEFAULT NULL, p_q3 NUMBER DEFAULT NULL,
                      p_q4 NUMBER DEFAULT NULL, p_q5 NUMBER DEFAULT NULL,
                      p_max_subsidy NUMBER DEFAULT NULL) IS
  BEGIN
    show(pkg_uhis_api.mutuelle(p_q1, p_q2, p_q3, p_q4, p_q5, p_max_subsidy),
         'Mutuelle simulation (Q3): households per district, RWF per year');
  EXCEPTION WHEN OTHERS THEN report_error(SQLCODE, SQLERRM);
  END mutuelle;

  PROCEDURE connections (p_budget NUMBER, p_service VARCHAR2 DEFAULT 'BOTH') IS
  BEGIN
    show(pkg_uhis_api.connections(p_budget, p_service),
         'Connection ranking (Q4): budget ' || fmt(p_budget) || ' RWF, ' || UPPER(p_service) ||
         '; most poor households per franc first');
  EXCEPTION WHEN OTHERS THEN report_error(SQLCODE, SQLERRM);
  END connections;

  PROCEDURE support IS
  BEGIN
    show(pkg_uhis_api.support_by_quintile, 'Support by consumption quintile (Q5): 1 = poorest');
    show(pkg_uhis_api.support_vs_need, 'Support compared with need (Q5): rank 1 = most under-served');
  EXCEPTION WHEN OTHERS THEN report_error(SQLCODE, SQLERRM);
  END support;

  ---------------------------------------------------------------------------- prediction
  PROCEDURE run_forecast IS
  BEGIN
    pkg_uhis_api.run_forecast;
  EXCEPTION WHEN OTHERS THEN report_error(SQLCODE, SQLERRM);
  END run_forecast;

  PROCEDURE backtest IS
  BEGIN
    show(pkg_uhis_api.forecast_accuracy,
         'Backtest: EICV3 + EICV4 predict EICV5 (old poverty line); error in points');
  EXCEPTION WHEN OTHERS THEN report_error(SQLCODE, SQLERRM);
  END backtest;

  PROCEDURE forecast IS
  BEGIN
    show(pkg_uhis_api.district_forecast, 'Poverty forecast 2027 (selected method), worst first');
  EXCEPTION WHEN OTHERS THEN report_error(SQLCODE, SQLERRM);
  END forecast;

  PROCEDURE alerts IS
  BEGIN
    show(pkg_uhis_api.alerts, 'Alerts written by the triggers, newest first');
  EXCEPTION WHEN OTHERS THEN report_error(SQLCODE, SQLERRM);
  END alerts;

  ---------------------------------------------------------------------------- Ask UHIS
  PROCEDURE ask (p_question VARCHAR2) IS
    l_answer CLOB;
    l_text   VARCHAR2(32767);
    l_cut    PLS_INTEGER;
  BEGIN
    say(' ');
    say('Q: ' || p_question);
    l_answer := pkg_uhis_api.ask(p_question);
    l_text   := REPLACE(DBMS_LOB.SUBSTR(l_answer, 32000, 1), CHR(13));
    -- print in lines of at most 100 characters: at a line break, else at the last space
    WHILE l_text IS NOT NULL LOOP
      l_cut := INSTR(SUBSTR(l_text, 1, 101), CHR(10));         -- a line break within reach
      IF l_cut = 0 AND LENGTH(l_text) > 100 THEN
        l_cut := INSTR(SUBSTR(l_text, 1, 101), ' ', -1);       -- the last space within reach
      END IF;
      IF l_cut > 0 THEN                                        -- print before it, drop it
        say('A: ' || RTRIM(SUBSTR(l_text, 1, l_cut - 1)));
        l_text := SUBSTR(l_text, l_cut + 1);
      ELSE                                                     -- short text, or no space at all
        say('A: ' || SUBSTR(l_text, 1, 100));
        l_text := SUBSTR(l_text, 101);
      END IF;
    END LOOP;
  EXCEPTION WHEN OTHERS THEN report_error(SQLCODE, SQLERRM);
  END ask;

  PROCEDURE warm_up IS
  BEGIN
    pkg_uhis_api.warm_up;
  EXCEPTION WHEN OTHERS THEN report_error(SQLCODE, SQLERRM);
  END warm_up;

  PROCEDURE ai_log (p_rows NUMBER DEFAULT 20) IS
  BEGIN
    show(pkg_uhis_api.ai_questions(p_rows), 'Ask UHIS log: questions, data area used, refused or not, prompt version');
  EXCEPTION WHEN OTHERS THEN report_error(SQLCODE, SQLERRM);
  END ai_log;

  ---------------------------------------------------------------------------- administration
  PROCEDURE load_report IS
  BEGIN
    show(pkg_uhis_api.load_report, 'EICV import runs');
  EXCEPTION WHEN OTHERS THEN report_error(SQLCODE, SQLERRM);
  END load_report;

  PROCEDURE rejected (p_run_id NUMBER DEFAULT NULL) IS
  BEGIN
    show(pkg_uhis_api.rejected_summary(p_run_id), 'Rejected and corrected rows, by reason');
  EXCEPTION WHEN OTHERS THEN report_error(SQLCODE, SQLERRM);
  END rejected;

  PROCEDURE audit_log (p_rows NUMBER DEFAULT 30) IS
  BEGIN
    show(pkg_uhis_api.audit_log(p_rows), 'Audit log, newest first');
  EXCEPTION WHEN OTHERS THEN report_error(SQLCODE, SQLERRM);
  END audit_log;

  PROCEDURE users IS
  BEGIN
    show(pkg_uhis_api.users, 'UHIS users');
  EXCEPTION WHEN OTHERS THEN report_error(SQLCODE, SQLERRM);
  END users;

  PROCEDURE create_user (p_username VARCHAR2, p_password VARCHAR2, p_full_name VARCHAR2,
                         p_role VARCHAR2, p_district_code NUMBER DEFAULT NULL) IS
  BEGIN
    pkg_uhis_api.create_user(p_username, p_password, p_full_name, p_role, p_district_code);
    say('User ' || LOWER(p_username) || ' created (' || UPPER(p_role) || ').');
  EXCEPTION WHEN OTHERS THEN report_error(SQLCODE, SQLERRM);
  END create_user;

  PROCEDURE set_status (p_username VARCHAR2, p_status VARCHAR2) IS
  BEGIN
    pkg_uhis_api.set_status(p_username, p_status);
    say('User ' || LOWER(p_username) || ' is now ' || UPPER(p_status) || '.');
  EXCEPTION WHEN OTHERS THEN report_error(SQLCODE, SQLERRM);
  END set_status;

  PROCEDURE reset_password (p_username VARCHAR2, p_new_password VARCHAR2) IS
  BEGIN
    pkg_uhis_api.reset_password(p_username, p_new_password);
    say('Password of ' || LOWER(p_username) || ' reset.');
  EXCEPTION WHEN OTHERS THEN report_error(SQLCODE, SQLERRM);
  END reset_password;

  PROCEDURE delete_user (p_username VARCHAR2) IS
  BEGIN
    pkg_uhis_api.delete_user(p_username);
    say('User ' || LOWER(p_username) || ' deleted.');
  EXCEPTION WHEN OTHERS THEN report_error(SQLCODE, SQLERRM);
  END delete_user;

END pkg_uhis_cli;
/
SHOW ERRORS PACKAGE BODY pkg_uhis_cli
