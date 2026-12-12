/*
  Project : Youth Jobs Tracker
  Student : Keza Uluat Kendra (29083)
  File    : menu/menu.sql
  Purpose : The Option B menu. Asks for the username, checks it (login), shows the options,
            reads a number and runs that option's file. Press F5 for each action.
*/

SET SERVEROUTPUT ON
SET VERIFY OFF

PROMPT ==============================================
PROMPT            YOUTH JOBS TRACKER - MENU
PROMPT ==============================================

ACCEPT v_user CHAR PROMPT 'Username: '

EXEC pkg_youth.login('&v_user');

PROMPT
PROMPT 1. View training programs       (job seeker, officer)
PROMPT 2. View my district             (job seeker)
PROMPT 3. District report              (admin, officer, analyst)
PROMPT 4. Join a program               (job seeker)
PROMPT 5. Create a program             (officer)
PROMPT 6. Close a program              (officer)
PROMPT 7. Run prediction               (analyst)
PROMPT 8. Activate or deactivate user  (admin)
PROMPT 9. Reload survey data           (admin)
PROMPT 0. Log out
PROMPT

ACCEPT v_choice CHAR PROMPT 'Choose an option (0-9): '

@@option&v_choice..sql &v_user

PROMPT
PROMPT Press F5 to choose another option.
