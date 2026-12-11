-- =====================================================================
-- Script  : 99_reset.sql
-- Project : CineRate - movie rating and recommendation system
-- Student : BARAHIRA SHIMWA ORGAN   ID: 28993
-- Run as  : SYSTEM on XEPDB1
-- Purpose : DELETES the CINERATE and AI_READER users and everything in them,
--           so that scripts 00-09 can be run again from zero.
--           WARNING: all CineRate data is lost. Use only for a fresh start.
-- =====================================================================
SET SERVEROUTPUT ON
BEGIN
  FOR u IN (SELECT username FROM dba_users WHERE username IN ('CINERATE', 'AI_READER')) LOOP
    -- close sessions of the user first, otherwise DROP USER fails with ORA-01940
    FOR s IN (SELECT sid, serial# FROM v$session WHERE username = u.username) LOOP
      EXECUTE IMMEDIATE 'ALTER SYSTEM KILL SESSION ''' || s.sid || ',' || s.serial# || ''' IMMEDIATE';
    END LOOP;
    EXECUTE IMMEDIATE 'DROP USER ' || u.username || ' CASCADE';
    DBMS_OUTPUT.PUT_LINE('dropped ' || u.username);
  END LOOP;
END;
/
