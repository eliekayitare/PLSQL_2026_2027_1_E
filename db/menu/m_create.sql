PROMPT Shares per service must add up to 1 (e.g. 0.3 0.3 0.4); weights use the defaults 0.4 / 0.3 / 0.3.
ACCEPT sname CHAR PROMPT 'Scenario name: '
ACCEPT sbud CHAR PROMPT 'Budget (RWF): '
ACCEPT shh CHAR PROMPT 'Share health: '
ACCEPT she CHAR PROMPT 'Share education: '
ACCEPT shw CHAR PROMPT 'Share water: '
EXEC pkg_uhis_cli.create_scenario(q'[&sname]', TO_NUMBER('&sbud'), TO_NUMBER('&shh'), TO_NUMBER('&she'), TO_NUMBER('&shw'))
ACCEPT sid CHAR PROMPT 'Id of the new scenario (shown above) to allocate now, Enter = skip: '
EXEC IF '&sid' IS NOT NULL THEN pkg_uhis_cli.allocate(TO_NUMBER('&sid')); END IF;
PAUSE Press Enter for the menu...
