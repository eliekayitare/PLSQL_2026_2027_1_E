-- D20: the ONLY rights of URUGO_API on URUGO: EXECUTE on the packages an interface calls.
-- Each of them checks the login, the ACTIVE status and the role before doing anything.
-- Not granted: PKG_IMPORT (loading is done by the owner), PKG_AUDIT (writing history directly),
-- and the calculation packages PKG_MUTUELLE / PKG_INFRASTRUCTURE (reached through
-- PKG_REPORTS, which checks the role first).
GRANT EXECUTE ON pkg_security   TO urugo_api;
GRANT EXECUTE ON pkg_assessment TO urugo_api;
GRANT EXECUTE ON pkg_scenario   TO urugo_api;
GRANT EXECUTE ON pkg_forecast   TO urugo_api;
GRANT EXECUTE ON pkg_reports    TO urugo_api;
-- phase 8: the prompts, the live facts and the question log; pkg_ask raises the same coded errors
-- (no comment after the ; : SQL*Plus would then send the ; to Oracle, ORA-00933)
GRANT EXECUTE ON pkg_ask_data   TO urugo_api;
GRANT EXECUTE ON pkg_errors     TO urugo_api;
SELECT table_name AS granted_to_urugo_api, privilege FROM user_tab_privs_made
 WHERE grantee = 'URUGO_API' ORDER BY 1;
