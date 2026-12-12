/*
  Project : Youth Jobs Tracker
  Student : Keza Uluat Kendra (29083)
  File    : menu/option4.sql
  Purpose : Option 4: join a program
*/

SET SERVEROUTPUT ON
SET VERIFY OFF

ACCEPT v_program CHAR PROMPT 'Program id: '

EXEC pkg_youth.enroll(pkg_youth.get_user_id('&1'), &v_program);
