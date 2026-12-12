/*
  Project : Youth Jobs Tracker
  Student : Keza Uluat Kendra (29083)
  File    : menu/option2.sql
  Purpose : Option 2: view my district
*/

SET SERVEROUTPUT ON
SET VERIFY OFF

EXEC pkg_youth.show_my_district(pkg_youth.get_user_id('&1'));
