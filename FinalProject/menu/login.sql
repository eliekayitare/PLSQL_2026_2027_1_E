/*
  Project : Youth Jobs Tracker
  Student : Keza Uluat Kendra (29083)
  File    : menu/login.sql
  Purpose : Log in to the menu with a username. Open from disk as youth_jobs and press F5.
*/

SET SERVEROUTPUT ON
SET VERIFY OFF

ACCEPT v_user CHAR PROMPT 'Username: '

EXEC pkg_youth.login('&v_user');

PROMPT
PROMPT Now open menu/menu.sql and press F5.
