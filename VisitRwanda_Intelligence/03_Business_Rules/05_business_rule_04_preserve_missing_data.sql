/*
PROJECT: VisitRwanda Intelligence
BUSINESS RULE 4: Preserve Missing Data

ORIGINAL RULE:
Missing data must remain missing; it must not automatically be changed to zero.

INSPECTION FINDINGS:
- ESTABLISHMENT contains NULL values in several fields.
- TOURISM_INVESTMENT contains a NULL investment value.
- Existing zero values were preserved as recorded values.
- NVL expressions found in cleaning procedures were used in
  rejection messages, not to replace stored values with zero.
- No automatic NULL-to-zero replacement was identified.

DECISION:
The rule is supported by the current data and procedure inspections.
No additional procedure is required.

STATUS: IMPLEMENTED / SUPPORTED BY INSPECTION

LIMITATION:
Future data-loading procedures must continue preserving NULL values.
*/

-- Read-only verification: confirm selected missing values remain NULL.

SELECT
    COUNT(*) AS TOTAL_RECORDS,
    COUNT(CASE WHEN DISTRICT_CODE IS NULL THEN 1 END) AS MISSING_DISTRICTS
FROM ESTABLISHMENT;

SELECT
    COUNT(*) AS TOTAL_RECORDS,
    COUNT(CASE WHEN OWNER_SEX_CODE IS NULL THEN 1 END) AS MISSING_OWNER_SEX
FROM ESTABLISHMENT;

SELECT
    COUNT(*) AS TOTAL_RECORDS,
    COUNT(CASE WHEN INVESTMENT_REGISTRATION_USD IS NULL THEN 1 END)
        AS MISSING_INVESTMENT_VALUES
FROM TOURISM_INVESTMENT;