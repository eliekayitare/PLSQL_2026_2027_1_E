SET SERVEROUTPUT ON SIZE UNLIMITED FORMAT WRAPPED
SET DEFINE ON
SET FEEDBACK OFF
SET LINESIZE 200
WHENEVER SQLERROR CONTINUE

@@00_config.sql

PROMPT ================= PART 1: setup as SYS =================
@@00_setup\01_users_and_grants.sql
@@00_setup\02_directory.sql
@@00_setup\03_network_acl.sql

PROMPT ================= PART 2: objects as COLDWATCH_PY =================
CONNECT &cw_user/&cw_pass@&db
SET SERVEROUTPUT ON SIZE UNLIMITED FORMAT WRAPPED
SET FEEDBACK OFF
SET LINESIZE 200

PROMPT --- tables
@@01_tables\01_access_tables.sql
@@01_tables\02_device_tables.sql
@@01_tables\03_beef_tables.sql
@@01_tables\04_outcome_tables.sql
@@01_tables\05_support_tables.sql
@@01_tables\06_indexes.sql

PROMPT --- seed data
@@02_seed\seed_data.sql

PROMPT --- shared packages
@@03_packages\01_pkg_rules.pks
@@03_packages\02_pkg_errors.pks
@@03_packages\03_pkg_security.pks
@@03_packages\03_pkg_security.pkb
@@03_packages\04_pkg_lookup.pks
@@03_packages\04_pkg_lookup.pkb
@@03_packages\05_pkg_predict.pks
@@03_packages\06_pkg_load.pks

PROMPT --- base views, then the prediction package that reads them
@@05_views\01_base_views.sql
@@03_packages\05_pkg_predict.pkb

PROMPT --- triggers (7 automatic + 5 audit); FOLLOWS needs the other trigger first
@@04_triggers\a2_trg_reading_quality.sql
@@04_triggers\a1_trg_reading_classify.sql
@@04_triggers\a5_trg_session_totals.sql
@@04_triggers\a3_trg_reading_alert.sql
@@04_triggers\a4_trg_batch_freshness.sql
@@04_triggers\a6_trg_block_unsafe_sale.sql
@@04_triggers\a7_trg_decision_status.sql
@@04_triggers\h1_trg_audit_users.sql
@@04_triggers\h2_trg_audit_batches.sql
@@04_triggers\h3_trg_audit_decisions.sql
@@04_triggers\h4_trg_audit_alerts.sql
@@04_triggers\h5_trg_audit_devices.sql

PROMPT --- the load and the role packages
@@03_packages\06_pkg_load.pkb
@@03_packages\07_pkg_admin.pks
@@03_packages\07_pkg_admin.pkb
@@03_packages\08_pkg_technician.pks
@@03_packages\08_pkg_technician.pkb
@@03_packages\09_pkg_butcher.pks
@@03_packages\09_pkg_butcher.pkb
@@03_packages\10_pkg_inspector.pks
@@03_packages\10_pkg_inspector.pkb

PROMPT --- question views, AI views, app views, reports
@@05_views\02_question_views.sql
@@05_views\03_ai_views.sql
@@05_views\04_app_views.sql
@@03_packages\11_pkg_report.pks
@@03_packages\11_pkg_report.pkb

PROMPT ================= PART 3: the AI package as AI_READER_PY =================
CONNECT &ai_user/&ai_pass@&db
SET SERVEROUTPUT ON SIZE UNLIMITED FORMAT WRAPPED
SET FEEDBACK OFF
SET LINESIZE 200
@@06_ai\pkg_ai.sql

PROMPT ================= PART 4: data as COLDWATCH_PY =================
CONNECT &cw_user/&cw_pass@&db
SET SERVEROUTPUT ON SIZE UNLIMITED FORMAT WRAPPED
SET FEEDBACK OFF
SET LINESIZE 200
@@03_packages\12_pkg_assistant.pks
@@03_packages\12_pkg_assistant.pkb

PROMPT --- load the real dataset (salim_admin = user 1)
EXEC pkg_load.run_load(p_user_id => 1);

PROMPT --- train and compare the two prediction methods
EXEC pkg_predict.train_and_evaluate(p_user_id => 1);

PROMPT --- create the sample batches at the butcheries
@@02_seed\reset_batches.sql

PROMPT --- check: this list must be EMPTY (every object VALID)
SELECT object_type, object_name, status
FROM   user_objects
WHERE  status <> 'VALID'
ORDER  BY object_type, object_name;

PROMPT --- what was built
SELECT object_type, COUNT(*) AS objects
FROM   user_objects
WHERE  object_type IN ('TABLE', 'VIEW', 'PACKAGE', 'PACKAGE BODY', 'TRIGGER')
GROUP  BY object_type
ORDER  BY object_type;

PROMPT ColdWatch installed. If the first list above is empty, everything compiled.
