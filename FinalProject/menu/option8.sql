/*
  Project : Youth Jobs Tracker
  Student : Keza Uluat Kendra (29083)
  File    : menu/option8.sql
  Purpose : Option 8: activate or deactivate a user
*/

SET SERVEROUTPUT ON
SET VERIFY OFF

ACCEPT v_target CHAR PROMPT 'Username to change: '
ACCEPT v_status CHAR PROMPT 'New status (ACTIVE or INACTIVE): '

EXEC pkg_youth.set_user_status(pkg_youth.get_user_id('&1'), '&v_target', '&v_status');
