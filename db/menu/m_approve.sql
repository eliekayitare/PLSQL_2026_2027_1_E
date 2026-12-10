PROMPT Four-eyes rule: you cannot approve a scenario you created.
ACCEPT sid CHAR PROMPT 'Scenario id to approve: '
EXEC pkg_uhis_cli.approve(TO_NUMBER('&sid'))
PAUSE Press Enter for the menu...
