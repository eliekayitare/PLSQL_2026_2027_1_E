VISITRWANDA INTELLIGENCE — YEARBOOK DATASETS (UNCLEANED COPIES)

Source workbook:
Rwanda Statistical Yearbook 2025, worksheet "TRAVEL and TOURISM ".
Source stated in the workbook tables: Rwanda Development Board (RDB).

IMPORTANT:
- These CSV files were extracted from Tables 9.2, 9.3, 9.4 and 9.5.
- Table 9.1 (Park Visits) is intentionally excluded because it duplicates the separate park-visits dataset already being staged in this project.
- The original Excel workbook has NOT been changed.
- These are deliberately uncleaned training/import copies. The listed defects below were introduced for this project and must NOT be attributed to the original RDB source.
- Numeric thousands separators were removed during extraction to make numeric fields easier to import; intentional invalid values and blanks remain.

FILE 1 — table_9_2_visitors_by_nationality_uncleaned.csv
Suggested staging table: STG_VISITORS_NATIONALITY
Suggested clean table: VISITORS_NATIONALITY
Grain: one row per year.
Columns: year; Rwandan resident count and percentage; foreign resident count and percentage; foreign visits count and percentage; total visitors.
Introduced issues: missing Rwandan resident count for 2011; text "unknown" in a percentage field for 2015; inconsistent total for 2018; duplicate 2019 row.
Original source period: 2008–2024 (17 annual observations).

FILE 2 — table_9_3_accommodation_by_district_uncleaned.csv
Suggested staging table: STG_ACCOMMODATION_DISTRICT
Suggested clean table: ACCOMMODATION_DISTRICT
Grain: one row per district, category and year. The original wide year columns were reshaped to long format.
Columns: district; category; year; value.
Introduced issues: missing Bugesera accommodation value for 2019; non-numeric "many" for Musanze room count in 2022; duplicate Rubavu room-count observation for 2024.
Includes district rows and the Rwanda (Total) rows as published.
Original source period: 2018–2024.

FILE 3 — table_9_4_gorilla_statistics_uncleaned.csv
Suggested staging table: STG_GORILLA_STATISTICS
Suggested clean table: GORILLA_STATISTICS
Grain: one row per year and metric. The original metric rows were reshaped to long format.
Columns: year; metric; value.
Introduced issues: missing New born value for 2020; negative monitored-gorilla value for 2022; duplicate New born observation for 2023.
Original source period: 2018–2024.

FILE 4 — table_9_5_tourism_investment_jobs_uncleaned.csv
Suggested staging table: STG_TOURISM_INVESTMENT
Suggested clean table: TOURISM_INVESTMENT
Grain: one row per year.
Columns: year; investment registration in USD; jobs to create.
Introduced issues: missing investment for 2019; non-numeric jobs text for 2021; negative investment for 2023; duplicate 2018 row.
Original source period: 2017–2024.

NEXT STEP:
Import each CSV into its suggested STG_ staging table. Do not clean these files before import. Keep the original workbook and these uncleaned copies unchanged as source/evidence. Cleaning and loading into the clean destination tables will be done in the next project phase.
