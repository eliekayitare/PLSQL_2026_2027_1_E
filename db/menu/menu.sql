-- One pass of the UHIS menu: show the choices, read one, run its script, come back.
-- The CASE turns the number into a script name (NEW_VALUE copies it into &next_script).
-- Separators use '=', never '-': in SQL*Plus a command line ENDING with '-' continues on the
-- next line, which swallowed the menu title and the ACCEPT (seen on screenshot, fixed 10-Dec).
PROMPT
PROMPT ===============================================================
PROMPT  QUESTIONS                         SCENARIOS (ANALYST)
PROMPT   1 District need (Q1)               7 Create a scenario + allocate
PROMPT   2 Support vs need (Q5)             8 Submit a scenario
PROMPT   3 Forecast and alerts (Q6)         9 Approve a scenario
PROMPT   4 List scenarios (Q2)             10 Reject a scenario
PROMPT   5 Show a scenario's allocation    11 New version of a scenario
PROMPT   6 Compare scenarios (Q2)
PROMPT  SIMULATIONS                        ADMINISTRATION
PROMPT  12 Mutuelle affordability (Q3)     16 Users
PROMPT  13 Water / electricity (Q4)        17 Audit log
PROMPT  ASK UHIS (AI)                      18 Import load report
PROMPT  14 Ask a question                  19 Who am I + my commands
PROMPT  15 Question log                    20 Change my password
PROMPT                                      0 Log out and exit
PROMPT ===============================================================
ACCEPT choice CHAR PROMPT 'Choice: '
COLUMN next_script NEW_VALUE next_script NOPRINT
SELECT CASE TRIM('&choice')
         WHEN '1'  THEN 'm_need'      WHEN '2'  THEN 'm_support'   WHEN '3'  THEN 'm_forecast'
         WHEN '4'  THEN 'm_scenarios' WHEN '5'  THEN 'm_show'      WHEN '6'  THEN 'm_compare'
         WHEN '7'  THEN 'm_create'    WHEN '8'  THEN 'm_submit'    WHEN '9'  THEN 'm_approve'
         WHEN '10' THEN 'm_reject'    WHEN '11' THEN 'm_version'   WHEN '12' THEN 'm_mutuelle'
         WHEN '13' THEN 'm_connect'   WHEN '14' THEN 'm_ask'       WHEN '15' THEN 'm_ailog'
         WHEN '16' THEN 'm_users'     WHEN '17' THEN 'm_audit'     WHEN '18' THEN 'm_load'
         WHEN '19' THEN 'm_whoami'    WHEN '20' THEN 'm_password'  WHEN '0'  THEN 'm_exit'
         ELSE 'm_unknown'
       END AS next_script
FROM dual;
@@&next_script..sql
