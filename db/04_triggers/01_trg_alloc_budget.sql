-- T1  trg_alloc_budget  (COMPOUND trigger on SCENARIO_ALLOCATION)            rules R6 + R3
--
-- Why a trigger when pkg_scenario already checks? The package protects the normal path.
-- The trigger protects the table when someone bypasses the package, for example an
-- UPDATE typed straight into SQL Developer.
--
--   each row      : the scenario must still be a DRAFT, otherwise -20106 (R6).
--   end of statement: the scenario's allocations must not add up to more than its budget,
--                   otherwise -20103 (R3), and the whole statement is undone.
--
-- Why COMPOUND? To add up the allocations we must read SCENARIO_ALLOCATION from a trigger
-- ON SCENARIO_ALLOCATION. In a row-level trigger that raises ORA-04091 "table is mutating"
-- (the table is half-changed while the statement runs). A compound trigger notes the
-- scenario ids in BEFORE EACH ROW, then adds up once in AFTER STATEMENT, when the table
-- is stable. Bonus: a statement that moves 1 franc from one district to another is
-- allowed, because only the final total is checked.

CREATE OR REPLACE TRIGGER trg_alloc_budget
  FOR INSERT OR UPDATE OR DELETE ON scenario_allocation
  COMPOUND TRIGGER

  -- the scenario ids touched by this statement; the id is the index, so each id once
  TYPE t_ids IS TABLE OF BOOLEAN INDEX BY PLS_INTEGER;
  g_ids t_ids;

  PROCEDURE note_scenario (p_scenario_id NUMBER) IS
    l_status policy_scenario.status%TYPE;
  BEGIN
    IF g_ids.EXISTS(p_scenario_id) THEN
      RETURN;                                   -- already checked in this statement
    END IF;
    SELECT status INTO l_status FROM policy_scenario WHERE scenario_id = p_scenario_id;
    IF l_status <> 'DRAFT' THEN
      pkg_errors.raise_error(pkg_errors.c_scenario_locked,
        'scenario ' || p_scenario_id || ' is ' || l_status || ': its allocations cannot change');
    END IF;
    g_ids(p_scenario_id) := TRUE;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      NULL;                                     -- no such scenario: the foreign key refuses it
  END note_scenario;

  BEFORE EACH ROW IS
  BEGIN
    IF NOT pkg_scenario.is_purging THEN         -- an ADMIN purge may delete locked rows
      IF UPDATING OR DELETING THEN
        note_scenario(:OLD.scenario_id);
      END IF;
      IF INSERTING OR UPDATING THEN
        note_scenario(:NEW.scenario_id);
      END IF;
    END IF;
  END BEFORE EACH ROW;

  AFTER STATEMENT IS
    l_id     PLS_INTEGER := g_ids.FIRST;
    l_budget policy_scenario.total_budget%TYPE;
    l_total  NUMBER;
  BEGIN
    WHILE l_id IS NOT NULL LOOP
      SELECT s.total_budget,
             (SELECT NVL(SUM(a.amount_rwf), 0) FROM scenario_allocation a WHERE a.scenario_id = s.scenario_id)
        INTO l_budget, l_total
        FROM policy_scenario s
       WHERE s.scenario_id = l_id;
      IF l_total > l_budget THEN
        pkg_errors.raise_error(pkg_errors.c_budget_exceeded,
          'scenario ' || l_id || ': allocations ' || l_total || ' RWF > budget ' || l_budget || ' RWF');
      END IF;
      l_id := g_ids.NEXT(l_id);
    END LOOP;
  END AFTER STATEMENT;

END trg_alloc_budget;
/
SHOW ERRORS TRIGGER trg_alloc_budget
