-- =====================================================================
-- File    : menu.sql  -  THE SIMPLE INTERFACE (Option B) in SQL Developer
-- How     : open this file in SQL Developer (connection Agri_prod_Management)
--           and press F5 (Run Script). Pop-up boxes ask for:
--             1. your user id   (1 admin, 2 officer, 3 / 5 data entry, 4 inactive)
--             2. an option number from the menu
--             3. the details for that option, separated by  |
--           The result appears in the Script Output tab.
--           Press F5 again for the next action.
-- =====================================================================
SET DEFINE ON
SET VERIFY OFF
SET FEEDBACK OFF
SET SERVEROUTPUT ON SIZE UNLIMITED FORMAT WRAPPED
SET LINESIZE 200

ACCEPT uid NUMBER PROMPT 'Your user id (1 admin, 2 officer, 3 data entry, 4 inactive):'

EXEC agri_ui_pkg.options(&uid)

ACCEPT opt NUMBER PROMPT 'Option number (see the menu in Script Output):'
ACCEPT det CHAR DEFAULT '' PROMPT 'Details separated by |  (empty = defaults). e.g. 2025 | Musanze  or a question for the AI:'

EXEC agri_ui_pkg.run_option(&uid, &opt, q'[&det]')

UNDEFINE uid
UNDEFINE opt
UNDEFINE det
SET DEFINE OFF
