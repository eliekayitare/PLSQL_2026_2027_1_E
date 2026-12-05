-- PURPOSE
-- Create a restricted household-analysis view for the Gemini notebook.
--
-- Run as EICV7 in XEPDB1 after transform.py has loaded EICV7_POVERTY.
-- Required privileges: CREATE VIEW. The view owner must have access to the
-- source table; when EICV7 owns both, no additional grant is needed.
-- If needed, a DBA connected to XEPDB1 can grant it with:
--   GRANT CREATE VIEW TO EICV7;
--
-- The view deliberately excludes HHID, CLUST, SOURCE_ROW, district,
-- consumption amounts, and poverty thresholds. It exposes only province and
-- urban/rural categories, household-size measures, survey weight, and the
-- recorded poverty code for aggregate analysis.
--
-- CREATE OR REPLACE VIEW creates this view or replaces its definition when
-- this script is run again.
CREATE OR REPLACE VIEW EICV7_ANALYSIS_V AS
SELECT PROVINCE,
       UR,
       AE,
       MEMBER,
       WEIGHT,
       POVERTY
FROM EICV7_POVERTY
WHERE POVERTY IN (1, 2, 3);
/

-- SHOW ERRORS reports compilation errors for the view, if any.
SHOW ERRORS VIEW EICV7_ANALYSIS_V;

-- Confirm that the view is visible to the connected EICV7 schema.
SELECT VIEW_NAME
FROM USER_VIEWS
WHERE VIEW_NAME = 'EICV7_ANALYSIS_V';

-- Preview column names and data types without returning household records.
SELECT COLUMN_NAME, DATA_TYPE
FROM USER_TAB_COLUMNS
WHERE TABLE_NAME = 'EICV7_ANALYSIS_V'
ORDER BY COLUMN_ID;
