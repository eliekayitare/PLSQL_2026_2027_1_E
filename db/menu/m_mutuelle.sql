PROMPT Contribution per person for quintiles Q1..Q5 (Enter = the configured value).
ACCEPT q1 CHAR PROMPT 'Q1: '
ACCEPT q2 CHAR PROMPT 'Q2: '
ACCEPT q3 CHAR PROMPT 'Q3: '
ACCEPT q4 CHAR PROMPT 'Q4: '
ACCEPT q5 CHAR PROMPT 'Q5: '
ACCEPT mx CHAR PROMPT 'Maximum subsidy per household (Enter = configured): '
EXEC pkg_uhis_cli.mutuelle(TO_NUMBER('&q1'), TO_NUMBER('&q2'), TO_NUMBER('&q3'), TO_NUMBER('&q4'), TO_NUMBER('&q5'), TO_NUMBER('&mx'))
PAUSE Press Enter for the menu...
