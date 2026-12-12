/*
  Project : Youth Jobs Tracker
  Student : Keza Uluat Kendra (29083)
  File    : menu/option7.sql
  Purpose : Option 7: run the prediction
*/

SET SERVEROUTPUT ON
SET VERIFY OFF

EXEC pkg_predict.run_prediction(pkg_youth.get_user_id('&1'));
