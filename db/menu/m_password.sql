ACCEPT oldpw CHAR PROMPT 'Current password: ' HIDE
ACCEPT newpw CHAR PROMPT 'New password: ' HIDE
EXEC pkg_uhis_cli.change_password(q'[&oldpw]', q'[&newpw]')
UNDEFINE oldpw
UNDEFINE newpw
PAUSE Press Enter for the menu...
