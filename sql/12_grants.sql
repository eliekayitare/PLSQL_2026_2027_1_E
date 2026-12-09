-- =====================================================================
-- 12_grants.sql  (run as RSAMS)
-- Least privilege:
--   RSAMS_APP (website)  : EXECUTE on the packages only. It cannot read or
--                          change any table directly, so every action
--                          goes through the PL/SQL role checks.
--   RSAMS_AI  (chatbot)  : SELECT on the read-only V_AI_* views only.
-- =====================================================================
GRANT EXECUTE ON pkg_security   TO rsams_app;
GRANT EXECUTE ON pkg_err        TO rsams_app;
GRANT EXECUTE ON pkg_data_ops   TO rsams_app;
GRANT EXECUTE ON pkg_admin      TO rsams_app;
GRANT EXECUTE ON pkg_analyst    TO rsams_app;
GRANT EXECUTE ON pkg_prediction TO rsams_app;
GRANT EXECUTE ON pkg_chat       TO rsams_app;

BEGIN
  FOR v IN (SELECT view_name FROM user_views WHERE view_name LIKE 'V\_AI\_%' ESCAPE '\') LOOP
    EXECUTE IMMEDIATE 'GRANT SELECT ON ' || v.view_name || ' TO rsams_ai';
    DBMS_OUTPUT.PUT_LINE('granted SELECT on ' || v.view_name || ' to RSAMS_AI');
  END LOOP;
END;
/
