-- Installs the interface packages in URUGO_API (decision D21). Run AFTER install.sql (the
-- URUGO packages and 03_packages/99_api_grants.sql must exist: these packages call them).
-- Run as URUGO_API from the db folder:  sqlplus urugo_api@localhost:1521/XEPDB1 '@08_api/install_api.sql'
SET FEEDBACK OFF
PROMPT ----- pkg_uhis_api (the one entry point: Option B and Electron)
@@01_pkg_uhis_api.sql
PROMPT ----- pkg_uhis_cli (Option B)
@@02_pkg_uhis_cli.sql
SELECT object_name, object_type, status FROM user_objects ORDER BY object_name, object_type;
PROMPT Try it:  SET SERVEROUTPUT ON SIZE UNLIMITED   then   EXEC pkg_uhis_cli.help
EXIT
