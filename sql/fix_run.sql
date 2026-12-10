-- fix_run.sql : adds the hotspot finder (innovation) to the existing database
PROMPT ===== 17 hotspot finder =====
@@17_hotspots.sql
PROMPT ===== compile errors (should be "no rows selected") =====
SET LINESIZE 200
COLUMN text FORMAT A120
SELECT name, type, line, position, text FROM user_errors ORDER BY name, sequence;
SELECT object_type, object_name FROM user_objects WHERE status = 'INVALID';
