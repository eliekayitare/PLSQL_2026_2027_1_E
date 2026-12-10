ACCEPT s1 CHAR PROMPT 'First scenario id: '
ACCEPT s2 CHAR PROMPT 'Second scenario id: '
ACCEPT s3 CHAR PROMPT 'Third scenario id (Enter = none): '
EXEC pkg_uhis_cli.compare(TO_NUMBER('&s1'), TO_NUMBER('&s2'), TO_NUMBER('&s3'))
PAUSE Press Enter for the menu...
