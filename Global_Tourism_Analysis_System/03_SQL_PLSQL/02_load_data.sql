-- Insert system roles

INSERT INTO roles (role_name, description)
VALUES (
    'ADMINISTRATOR',
    'Manages users, permissions and system configuration'
);

INSERT INTO roles (role_name, description)
VALUES (
    'TOURISM_OFFICER',
    'Monitors tourism records, reports and alerts'
);

INSERT INTO roles (role_name, description)
VALUES (
    'TOURISM_ANALYST',
    'Analyzes tourism trends and generates predictions'
);

COMMIT;


SELECT * FROM roles;

INSERT INTO data_sources (
    source_name,
    source_url,
    license_type
)
VALUES (
    'World Bank - World Development Indicators',
    'https://data.worldbank.org',
    'CC BY 4.0'
);

COMMIT;


SELECT * FROM data_sources;


INSERT INTO tourism_indicators (
    indicator_code, indicator_name, unit_of_measure
)
VALUES (
    'ST.INT.ARVL',
    'International tourism arrivals',
    'Arrivals'
);

INSERT INTO tourism_indicators (
    indicator_code, indicator_name, unit_of_measure
)
VALUES (
    'ST.INT.DPRT',
    'International tourism departures',
    'Departures'
);

INSERT INTO tourism_indicators (
    indicator_code, indicator_name, unit_of_measure
)
VALUES (
    'ST.INT.RCPT.CD',
    'International tourism receipts',
    'USD'
);

INSERT INTO tourism_indicators (
    indicator_code, indicator_name, unit_of_measure
)
VALUES (
    'ST.INT.XPND.CD',
    'International tourism expenditure',
    'USD'
);

INSERT INTO tourism_indicators (
    indicator_code, indicator_name, unit_of_measure
)
VALUES (
    'ST.INT.RCPT.XP.ZS',
    'Tourism receipts percentage of exports',
    'Percentage'
);

INSERT INTO tourism_indicators (
    indicator_code, indicator_name, unit_of_measure
)
VALUES (
    'ST.INT.XPND.MP.ZS',
    'Tourism expenditure percentage of imports',
    'Percentage'
);

COMMIT;

SELECT * FROM tourism_indicators;

SELECT 'ROLES' AS table_name, COUNT(*) AS total_records
FROM roles

UNION ALL

SELECT 'DATA_SOURCES', COUNT(*)
FROM data_sources

UNION ALL

SELECT 'TOURISM_INDICATORS', COUNT(*)
FROM tourism_indicators;
