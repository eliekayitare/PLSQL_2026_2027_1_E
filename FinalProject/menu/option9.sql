/*
  Project : Youth Jobs Tracker
  Student : Keza Uluat Kendra (29083)
  File    : menu/option9.sql
  Purpose : Option 9: reload the survey data (admin only)
*/

SET SERVEROUTPUT ON
SET VERIFY OFF

EXEC pkg_youth.reload_data(pkg_youth.get_user_id('&1'));
