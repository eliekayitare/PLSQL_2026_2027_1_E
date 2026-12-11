-- =====================================================================
-- 16_create_ai_reader.sql   
-- Creates the READ-ONLY database user that the AI uses.
-- It gets NO tables and NO rights except to log in. Script 17 then gives it SELECT on a few views, and nothing else.
-- =====================================================================
ALTER SESSION SET CONTAINER = XEPDB1;
CREATE USER ai_reader IDENTIFIED BY "AUCA2025";
GRANT CREATE SESSION TO ai_reader;
