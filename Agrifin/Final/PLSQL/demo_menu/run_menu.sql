SET SERVEROUTPUT ON
SET VERIFY OFF
SET DEFINE ON

PROMPT ==========================================
PROMPT       AGRIFIN PL/SQL RULE DEMO
PROMPT ==========================================
PROMPT 1. Check whether a farmer is ACTIVE (BR1)
PROMPT 2. Compare harvest listing price with WFP benchmark (BR2)
PROMPT 3. Check loan request against the two-season 50% cap (BR3)
PROMPT 4. Check proposed interest rate against the 15% ceiling (BR4)
PROMPT 0. Exit
PROMPT ==========================================

ACCEPT v_choice NUMBER PROMPT 'Enter your choice (0-4): '

COLUMN next_file NEW_VALUE run_file NOPRINT
SELECT CASE &v_choice
         WHEN 1 THEN 'menu_opt1.sql'
         WHEN 2 THEN 'menu_opt2.sql'
         WHEN 3 THEN 'menu_opt3.sql'
         WHEN 4 THEN 'menu_opt4.sql'
         WHEN 0 THEN 'menu_opt0.sql'
         ELSE 'menu_invalid.sql'
       END AS next_file
FROM dual;

@@&run_file
