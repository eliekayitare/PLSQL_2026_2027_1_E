/*
  Project : Youth Jobs Tracker
  Student : Keza Uluat Kendra (29083)
  File    : menu/option1.sql
  Purpose : Option 1: view training programs
*/

SET SERVEROUTPUT ON
SET VERIFY OFF

EXEC pkg_youth.show_programs(pkg_youth.get_user_id('&1'));
