ACCEPT bud CHAR PROMPT 'Budget (RWF): '
ACCEPT svc CHAR DEFAULT 'BOTH' PROMPT 'WATER, ELECTRICITY or BOTH [BOTH]: '
EXEC pkg_uhis_cli.connections(TO_NUMBER('&bud'), UPPER(q'[&svc]'))
PAUSE Press Enter for the menu...
