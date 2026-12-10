ACCEPT sid CHAR PROMPT 'Scenario id to reject: '
ACCEPT why CHAR PROMPT 'Reason: '
EXEC pkg_uhis_cli.reject(TO_NUMBER('&sid'), q'[&why]')
PAUSE Press Enter for the menu...
