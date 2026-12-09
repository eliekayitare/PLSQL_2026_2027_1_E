-- ERD and data dictionary, GENERATED from Oracle's data dictionary (never drawn by hand, so it
-- always matches the schema). Writes:
--   docs/erd.mmd  the diagram alone, for the image of the report:
--                 npx -y @mermaid-js/mermaid-cli -i docs/erd.mmd -o docs/erd.png -b white -s 2
--   docs/erd.md   the diagram (GitHub draws it) and the data dictionary:
--   1. a Mermaid ER diagram
--      - every table with its key columns (PK, FK, UK)
--      - one line per foreign key, cardinality read from the constraints:
--          parent side  ||  the FK column is NOT NULL (exactly one parent)
--                       |o  the FK column may be NULL (zero or one parent)
--          child side   o{  zero or many children
--                       o|  zero or one child: the FK column is also unique (one-to-one)
--   2. the data dictionary: every column with its type, NULL rule and keys
-- Staging tables (STG_*, external tables over the CSV files) are left out.
-- Run as URUGO from the db folder:  sqlplus urugo@localhost:1521/XEPDB1 '@10_docs/erd.sql'
SET TERMOUT OFF FEEDBACK OFF VERIFY OFF TRIMSPOOL ON PAGESIZE 0 LINESIZE 32767
SET SERVEROUTPUT ON SIZE UNLIMITED FORMAT WRAPPED
VARIABLE g_erd CLOB

-- ===== 1. the diagram, built once into :g_erd and written to docs/erd.mmd
SPOOL ../docs/erd.mmd
DECLARE
  l_erd CLOB;

  PROCEDURE p (p_line VARCHAR2 DEFAULT NULL) IS            -- one line of the diagram
  BEGIN
    l_erd := l_erd || p_line || CHR(10);
    DBMS_OUTPUT.PUT_LINE(p_line);
  END p;

  -- 'PK', 'FK', 'UK' or a combination such as 'PK, FK', for one column
  FUNCTION keys_of (p_table VARCHAR2, p_column VARCHAR2) RETURN VARCHAR2 IS
    l_keys VARCHAR2(20);
  BEGIN
    SELECT LISTAGG(DISTINCT DECODE(c.constraint_type, 'P', 'PK', 'R', 'FK', 'U', 'UK'), ', ')
             WITHIN GROUP (ORDER BY DECODE(c.constraint_type, 'P', 1, 'R', 2, 3))
      INTO l_keys
      FROM user_constraints c
      JOIN user_cons_columns cc ON cc.constraint_name = c.constraint_name
     WHERE c.table_name = p_table AND cc.column_name = p_column
       AND c.constraint_type IN ('P', 'R', 'U');
    RETURN l_keys;
  END keys_of;
BEGIN
  p('erDiagram');

  -- 1a. relationships: one per foreign key
  FOR r IN (SELECT c.constraint_name, c.table_name AS child, pk.table_name AS parent,
                   LISTAGG(LOWER(cc.column_name), ', ') WITHIN GROUP (ORDER BY cc.position) AS cols,
                   MAX(tc.nullable) AS any_nullable,
                   -- the FK columns are exactly the columns of a PK or UK of the child: one-to-one
                   (SELECT COUNT(*)
                      FROM user_constraints u
                     WHERE u.table_name = c.table_name AND u.constraint_type IN ('P', 'U')
                       AND (SELECT LISTAGG(column_name, ',') WITHIN GROUP (ORDER BY column_name)
                              FROM user_cons_columns WHERE constraint_name = u.constraint_name)
                         = (SELECT LISTAGG(column_name, ',') WITHIN GROUP (ORDER BY column_name)
                              FROM user_cons_columns WHERE constraint_name = c.constraint_name)) AS unique_fk
              FROM user_constraints c
              JOIN user_constraints pk  ON pk.constraint_name = c.r_constraint_name
              JOIN user_cons_columns cc ON cc.constraint_name = c.constraint_name
              JOIN user_tab_columns tc  ON tc.table_name = c.table_name AND tc.column_name = cc.column_name
             WHERE c.constraint_type = 'R'
             GROUP BY c.constraint_name, c.table_name, pk.table_name
             ORDER BY pk.table_name, c.table_name, c.constraint_name) LOOP
    p('  ' || r.parent || ' ' || CASE WHEN r.any_nullable = 'Y' THEN '|o' ELSE '||' END || '--' ||
      CASE WHEN r.unique_fk > 0 THEN 'o|' ELSE 'o{' END || ' ' || r.child || ' : "' || r.cols || '"');
  END LOOP;

  -- 1b. entities with their key columns
  FOR t IN (SELECT table_name FROM user_tables WHERE table_name NOT LIKE 'STG%' ORDER BY table_name) LOOP
    p('  ' || t.table_name || ' {');
    FOR c IN (SELECT column_name, REGEXP_REPLACE(data_type, '\(.*\)') AS data_type
                FROM user_tab_columns
               WHERE table_name = t.table_name
                 AND column_name IN (SELECT cc.column_name
                                       FROM user_cons_columns cc
                                       JOIN user_constraints c ON c.constraint_name = cc.constraint_name
                                      WHERE c.table_name = t.table_name AND c.constraint_type IN ('P', 'R', 'U'))
               ORDER BY column_id) LOOP
      p('    ' || c.data_type || ' ' || LOWER(c.column_name) || ' ' || keys_of(t.table_name, c.column_name));
    END LOOP;
    p('  }');
  END LOOP;
  :g_erd := l_erd;
END;
/
SPOOL OFF

-- ===== 2. docs/erd.md: the same diagram for GitHub, then the data dictionary
SPOOL ../docs/erd.md
DECLARE
  l_tables NUMBER;
  l_fks    NUMBER;
  l_erd    CLOB := :g_erd;
  l_pos    PLS_INTEGER := 1;
  l_next   PLS_INTEGER;

  PROCEDURE p (p_line VARCHAR2 DEFAULT NULL) IS
  BEGIN
    DBMS_OUTPUT.PUT_LINE(p_line);
  END p;

  FUNCTION keys_of (p_table VARCHAR2, p_column VARCHAR2) RETURN VARCHAR2 IS
    l_keys VARCHAR2(20);
  BEGIN
    SELECT LISTAGG(DISTINCT DECODE(c.constraint_type, 'P', 'PK', 'R', 'FK', 'U', 'UK'), ', ')
             WITHIN GROUP (ORDER BY DECODE(c.constraint_type, 'P', 1, 'R', 2, 3))
      INTO l_keys
      FROM user_constraints c
      JOIN user_cons_columns cc ON cc.constraint_name = c.constraint_name
     WHERE c.table_name = p_table AND cc.column_name = p_column
       AND c.constraint_type IN ('P', 'R', 'U');
    RETURN l_keys;
  END keys_of;
BEGIN
  SELECT COUNT(*) INTO l_tables FROM user_tables WHERE table_name NOT LIKE 'STG%';
  SELECT COUNT(*) INTO l_fks FROM user_constraints WHERE constraint_type = 'R';

  p('# UHIS: entity-relationship diagram and data dictionary');
  p;
  p('> Generated by `db/10_docs/erd.sql` from the data dictionary of schema URUGO on ' ||
    TO_CHAR(SYSDATE, 'DD Mon YYYY') || ': ' || l_tables || ' tables, ' || l_fks ||
    ' foreign keys. Do not edit by hand: change the schema and run the script again.');
  p;
  p('The diagram shows the key columns of each table (all columns are in the dictionary below).');
  p('Lines: `||` exactly one, `|o` zero or one (the foreign key may be NULL), `o{` zero or many,');
  p('`o|` zero or one (the foreign key is also unique: one-to-one). The label is the foreign key column.');
  p('Image for the report: [erd.png](erd.png), rendered from [erd.mmd](erd.mmd).');
  p;
  p('```mermaid');
  LOOP                                                     -- the diagram, line by line
    l_next := DBMS_LOB.INSTR(l_erd, CHR(10), l_pos);
    EXIT WHEN l_next = 0 OR l_next IS NULL;
    p(DBMS_LOB.SUBSTR(l_erd, l_next - l_pos, l_pos));
    l_pos := l_next + 1;
  END LOOP;
  p('```');

  -- data dictionary
  p;
  p('## Data dictionary');
  FOR t IN (SELECT t.table_name, c.comments
              FROM user_tables t LEFT JOIN user_tab_comments c ON c.table_name = t.table_name
             WHERE t.table_name NOT LIKE 'STG%' ORDER BY t.table_name) LOOP
    p;
    p('### ' || t.table_name);
    p;
    IF t.comments IS NOT NULL THEN
      p(t.comments);
      p;
    END IF;
    p('| Column | Type | Null | Key |');
    p('|---|---|---|---|');
    FOR c IN (SELECT column_name, nullable,
                     data_type || CASE
                       WHEN data_type IN ('VARCHAR2', 'CHAR') THEN '(' || char_length || ')'
                       WHEN data_type = 'NUMBER' AND data_precision IS NOT NULL
                         THEN '(' || data_precision || NULLIF(',' || data_scale, ',0') || ')'
                     END AS full_type
                FROM user_tab_columns WHERE table_name = t.table_name ORDER BY column_id) LOOP
      p('| ' || LOWER(c.column_name) || ' | ' || c.full_type || ' | ' ||
        CASE c.nullable WHEN 'N' THEN 'NOT NULL' ELSE 'null' END || ' | ' ||
        keys_of(t.table_name, c.column_name) || ' |');
    END LOOP;
  END LOOP;
END;
/
SPOOL OFF
SET TERMOUT ON
PROMPT docs/erd.mmd (diagram) and docs/erd.md (diagram + data dictionary) written.
EXIT
