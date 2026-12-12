-- ======================================================================================================================
-- SafeHer | 17a_ai_user.sql
-- PURPOSE: Create a read-only user for the AI. It can log in (CREATE SESSION) and nothing else.
-- It gets access to the views in script 17b. Run this script as SYSTEM, in XEPDB1.

-- AUTHOR: Munyemana Umuhoza Delice Christella | ID: 28208
-- ======================================================================================================================


CREATE USER safeher_ai IDENTIFIED BY "PASSWORD_HERE";

GRANT CREATE SESSION TO safeher_ai;