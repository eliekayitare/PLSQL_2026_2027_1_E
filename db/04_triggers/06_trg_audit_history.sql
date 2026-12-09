-- History triggers: who changed what, from which value to which value, and when.
--
-- The tables whose values steer the results: the rule limits (SCENARIO_PARAMETER), the
-- connection costs (SERVICE_COST), the programme budgets (GOVERNMENT_PROGRAM) and the users
-- (SYSTEM_USER). Packages already log their DECISIONS (SCENARIO_APPROVE, PASSWORD_RESET...);
-- these triggers log the DATA change itself, including a change typed straight into
-- SQL Developer that no package ever saw.
--
--   action     INSERT / UPDATE / DELETE        record_key  the row
--   old_value  "column=value; " for each column that changed (UPDATE), or the old row (DELETE)
--   new_value  the same after the change
--   username   the UHIS user logged in (pkg_security), else the database account
--
-- Written in the same transaction (pkg_audit.log_change): no history for a rolled-back change.
-- An UPDATE that writes the same values again leaves no row.
-- A password hash is NEVER copied into the history: only "(changed)".
-- Never call pkg_security.require_role from here: it reads SYSTEM_USER, and a row trigger
-- on SYSTEM_USER that reads SYSTEM_USER fails with ORA-04091 (mutating table).

CREATE OR REPLACE TRIGGER trg_audit_scenario_parameter
  AFTER INSERT OR UPDATE OR DELETE ON scenario_parameter
  FOR EACH ROW
DECLARE
  l_old VARCHAR2(4000);
  l_new VARCHAR2(4000);
  l_key VARCHAR2(60) := SUBSTR(NVL(TO_CHAR(NVL(:NEW.scenario_id, :OLD.scenario_id)), 'global') || ':' ||
                               NVL(:NEW.param_name, :OLD.param_name), 1, 60);
BEGIN
  IF INSERTING THEN
    pkg_audit.log_change('INSERT', 'SCENARIO_PARAMETER', l_key, NULL,
                         'param_value=' || :NEW.param_value || '; unit=' || :NEW.unit);
  ELSIF DELETING THEN
    pkg_audit.log_change('DELETE', 'SCENARIO_PARAMETER', l_key,
                         'param_value=' || :OLD.param_value || '; unit=' || :OLD.unit, NULL);
  ELSE
    pkg_audit.add_diff(l_old, l_new, 'param_name',    :OLD.param_name,    :NEW.param_name);
    pkg_audit.add_diff(l_old, l_new, 'param_value',   :OLD.param_value,   :NEW.param_value);
    pkg_audit.add_diff(l_old, l_new, 'unit',          :OLD.unit,          :NEW.unit);
    pkg_audit.add_diff(l_old, l_new, 'source_note',   :OLD.source_note,   :NEW.source_note);
    pkg_audit.add_diff(l_old, l_new, 'is_assumption', :OLD.is_assumption, :NEW.is_assumption);
    IF l_new IS NOT NULL THEN
      pkg_audit.log_change('UPDATE', 'SCENARIO_PARAMETER', l_key, l_old, l_new);
    END IF;
  END IF;
END trg_audit_scenario_parameter;
/
SHOW ERRORS TRIGGER trg_audit_scenario_parameter

CREATE OR REPLACE TRIGGER trg_audit_service_cost
  AFTER INSERT OR UPDATE OR DELETE ON service_cost
  FOR EACH ROW
DECLARE
  l_old VARCHAR2(4000);
  l_new VARCHAR2(4000);
  l_key VARCHAR2(60) := 'cost ' || NVL(:NEW.service_cost_id, :OLD.service_cost_id);
BEGIN
  IF INSERTING THEN
    pkg_audit.log_change('INSERT', 'SERVICE_COST', l_key, NULL,
                         'category=' || :NEW.service_category_id || '; ' || :NEW.cost_type || '=' ||
                         :NEW.amount_rwf || '; valid_from=' || TO_CHAR(:NEW.valid_from, 'YYYY-MM-DD'));
  ELSIF DELETING THEN
    pkg_audit.log_change('DELETE', 'SERVICE_COST', l_key,
                         'category=' || :OLD.service_category_id || '; ' || :OLD.cost_type || '=' ||
                         :OLD.amount_rwf || '; valid_from=' || TO_CHAR(:OLD.valid_from, 'YYYY-MM-DD'), NULL);
  ELSE
    pkg_audit.add_diff(l_old, l_new, 'amount_rwf',    :OLD.amount_rwf,    :NEW.amount_rwf);
    pkg_audit.add_diff(l_old, l_new, 'cost_type',     :OLD.cost_type,     :NEW.cost_type);
    pkg_audit.add_diff(l_old, l_new, 'source_note',   :OLD.source_note,   :NEW.source_note);
    pkg_audit.add_diff(l_old, l_new, 'is_assumption', :OLD.is_assumption, :NEW.is_assumption);
    pkg_audit.add_diff(l_old, l_new, 'valid_from',
                       TO_CHAR(:OLD.valid_from, 'YYYY-MM-DD'), TO_CHAR(:NEW.valid_from, 'YYYY-MM-DD'));
    IF l_new IS NOT NULL THEN
      pkg_audit.log_change('UPDATE', 'SERVICE_COST', l_key, l_old, l_new);
    END IF;
  END IF;
END trg_audit_service_cost;
/
SHOW ERRORS TRIGGER trg_audit_service_cost

CREATE OR REPLACE TRIGGER trg_audit_government_program
  AFTER INSERT OR UPDATE OR DELETE ON government_program
  FOR EACH ROW
DECLARE
  l_old VARCHAR2(4000);
  l_new VARCHAR2(4000);
  l_key VARCHAR2(60) := NVL(:NEW.code, :OLD.code);
BEGIN
  IF INSERTING THEN
    pkg_audit.log_change('INSERT', 'GOVERNMENT_PROGRAM', l_key, NULL,
                         'total_budget=' || :NEW.total_budget || '; remaining_funds=' || :NEW.remaining_funds);
  ELSIF DELETING THEN
    pkg_audit.log_change('DELETE', 'GOVERNMENT_PROGRAM', l_key,
                         'total_budget=' || :OLD.total_budget || '; remaining_funds=' || :OLD.remaining_funds, NULL);
  ELSE
    pkg_audit.add_diff(l_old, l_new, 'code',            :OLD.code,            :NEW.code);
    pkg_audit.add_diff(l_old, l_new, 'name',            :OLD.name,            :NEW.name);
    pkg_audit.add_diff(l_old, l_new, 'fiscal_year',     :OLD.fiscal_year,     :NEW.fiscal_year);
    pkg_audit.add_diff(l_old, l_new, 'total_budget',    :OLD.total_budget,    :NEW.total_budget);
    pkg_audit.add_diff(l_old, l_new, 'remaining_funds', :OLD.remaining_funds, :NEW.remaining_funds);
    pkg_audit.add_diff(l_old, l_new, 'status',          :OLD.status,          :NEW.status);
    IF l_new IS NOT NULL THEN
      pkg_audit.log_change('UPDATE', 'GOVERNMENT_PROGRAM', l_key, l_old, l_new);
    END IF;
  END IF;
END trg_audit_government_program;
/
SHOW ERRORS TRIGGER trg_audit_government_program

CREATE OR REPLACE TRIGGER trg_audit_system_user
  AFTER INSERT OR UPDATE OR DELETE ON system_user
  FOR EACH ROW
DECLARE
  l_old VARCHAR2(4000);
  l_new VARCHAR2(4000);
  l_key VARCHAR2(60) := NVL(:NEW.username, :OLD.username);
BEGIN
  IF INSERTING THEN
    pkg_audit.log_change('INSERT', 'SYSTEM_USER', l_key, NULL,
                         'role=' || :NEW.role || '; status=' || :NEW.status ||
                         '; district_id=' || NVL(TO_CHAR(:NEW.district_id), '(null)'));
  ELSIF DELETING THEN
    pkg_audit.log_change('DELETE', 'SYSTEM_USER', l_key,
                         'role=' || :OLD.role || '; status=' || :OLD.status, NULL);
  ELSE
    pkg_audit.add_diff(l_old, l_new, 'username',    :OLD.username,    :NEW.username);
    pkg_audit.add_diff(l_old, l_new, 'full_name',   :OLD.full_name,   :NEW.full_name);
    pkg_audit.add_diff(l_old, l_new, 'role',        :OLD.role,        :NEW.role);
    pkg_audit.add_diff(l_old, l_new, 'status',      :OLD.status,      :NEW.status);
    pkg_audit.add_diff(l_old, l_new, 'district_id', :OLD.district_id, :NEW.district_id);
    IF pkg_audit.differs(:OLD.password_hash, :NEW.password_hash) THEN
      l_old := l_old || 'password=(old); ';
      l_new := l_new || 'password=(changed); ';          -- never the hash itself
    END IF;
    IF l_new IS NOT NULL THEN
      pkg_audit.log_change('UPDATE', 'SYSTEM_USER', l_key, l_old, l_new);
    END IF;
  END IF;
END trg_audit_system_user;
/
SHOW ERRORS TRIGGER trg_audit_system_user
