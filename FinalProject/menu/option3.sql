/*
  Project : Youth Jobs Tracker
  Student : Keza Uluat Kendra (29083)
  File    : menu/option3.sql
  Purpose : Option 3: district report
*/

SET SERVEROUTPUT ON
SET VERIFY OFF

EXEC pkg_youth.show_district_report(pkg_youth.get_user_id('&1'));
