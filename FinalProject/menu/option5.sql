/*
  Project : Youth Jobs Tracker
  Student : Keza Uluat Kendra (29083)
  File    : menu/option5.sql
  Purpose : Option 5: create a program
*/

SET SERVEROUTPUT ON
SET VERIFY OFF

ACCEPT v_district CHAR PROMPT 'District: '
ACCEPT v_name CHAR PROMPT 'Program name: '
ACCEPT v_places CHAR PROMPT 'Number of places: '

EXEC pkg_youth.create_program(pkg_youth.get_user_id('&1'), '&v_district', '&v_name', &v_places);
