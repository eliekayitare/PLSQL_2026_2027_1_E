/*
================================================================================
PROJECT: RWANDA ELDERLY CARE AND BENEFITS MANAGEMENT SYSTEM (RECBMS)
COURSE: INSY 8311 - DATABASE DEVELOPMENT WITH PL/SQL
STUDENT: UMWALI KEZA KENIA
STUDENT ID: 29079

FILE: 03_data_population.sql

DESCRIPTION:
This script documents the population of RECBMS operational tables with
demonstration records for system testing and analysis.

POPULATED TABLES:
1. BENEFIT_TYPES
2. SERVICE_PROVIDERS
3. BENEFICIARIES
4. BENEFIT_APPLICATIONS
5. BENEFIT_PAYMENTS
6. HEALTHCARE_ASSISTANCE
7. BENEFIT_USAGE
8. BENEFICIARY_FOLLOWUPS

NOTE:
The operational records were already generated and populated in the
RECBMS_USER schema.

All synthetic demonstration records are distinguishable from the
real EICV7 dataset.
================================================================================
*/

SET SERVEROUTPUT ON;

PROMPT ============================================================
PROMPT RECBMS - OPERATIONAL DATA POPULATION
PROMPT ============================================================

PROMPT Existing operational data population summary:

SELECT 'BENEFIT_TYPES' AS TABLE_NAME, COUNT(*) AS TOTAL_RECORDS
FROM BENEFIT_TYPES
UNION ALL
SELECT 'SERVICE_PROVIDERS', COUNT(*)
FROM SERVICE_PROVIDERS
UNION ALL
SELECT 'BENEFICIARIES', COUNT(*)
FROM BENEFICIARIES
UNION ALL
SELECT 'BENEFIT_APPLICATIONS', COUNT(*)
FROM BENEFIT_APPLICATIONS
UNION ALL
SELECT 'BENEFIT_PAYMENTS', COUNT(*)
FROM BENEFIT_PAYMENTS
UNION ALL
SELECT 'HEALTHCARE_ASSISTANCE', COUNT(*)
FROM HEALTHCARE_ASSISTANCE
UNION ALL
SELECT 'BENEFIT_USAGE', COUNT(*)
FROM BENEFIT_USAGE
UNION ALL
SELECT 'BENEFICIARY_FOLLOWUPS', COUNT(*)
FROM BENEFICIARY_FOLLOWUPS;

PROMPT ============================================================
PROMPT BENEFIT CATEGORY DISTRIBUTION
PROMPT ============================================================

SELECT BENEFIT_CATEGORY,
       COUNT(*) AS TOTAL_BENEFIT_TYPES
FROM BENEFIT_TYPES
GROUP BY BENEFIT_CATEGORY
ORDER BY BENEFIT_CATEGORY;

PROMPT ============================================================
PROMPT SERVICE PROVIDER DISTRIBUTION
PROMPT ============================================================

SELECT PROVIDER_TYPE,
       COUNT(*) AS TOTAL_PROVIDERS
FROM SERVICE_PROVIDERS
GROUP BY PROVIDER_TYPE
ORDER BY PROVIDER_TYPE;

PROMPT ============================================================
PROMPT BENEFICIARY DISTRIBUTION BY PROVINCE
PROMPT ============================================================

SELECT PROVINCE,
       COUNT(*) AS TOTAL_BENEFICIARIES
FROM BENEFICIARIES
GROUP BY PROVINCE
ORDER BY PROVINCE;

PROMPT ============================================================
PROMPT BENEFIT APPLICATION STATUS
PROMPT ============================================================

SELECT APPLICATION_STATUS,
       COUNT(*) AS TOTAL_APPLICATIONS
FROM BENEFIT_APPLICATIONS
GROUP BY APPLICATION_STATUS
ORDER BY APPLICATION_STATUS;

PROMPT ============================================================
PROMPT BENEFIT PAYMENT STATUS
PROMPT ============================================================

SELECT PAYMENT_STATUS,
       COUNT(*) AS TOTAL_PAYMENTS
FROM BENEFIT_PAYMENTS
GROUP BY PAYMENT_STATUS
ORDER BY PAYMENT_STATUS;

PROMPT ============================================================
PROMPT HEALTHCARE ASSISTANCE STATUS
PROMPT ============================================================

SELECT ASSISTANCE_STATUS,
       COUNT(*) AS TOTAL_HEALTHCARE_RECORDS
FROM HEALTHCARE_ASSISTANCE
GROUP BY ASSISTANCE_STATUS
ORDER BY ASSISTANCE_STATUS;

PROMPT ============================================================
PROMPT BENEFIT USAGE STATUS
PROMPT ============================================================

SELECT USAGE_STATUS,
       COUNT(*) AS TOTAL_USAGE_RECORDS
FROM BENEFIT_USAGE
GROUP BY USAGE_STATUS
ORDER BY USAGE_STATUS;

PROMPT ============================================================
PROMPT BENEFICIARY FOLLOW-UP STATUS
PROMPT ============================================================

SELECT FOLLOWUP_STATUS,
       COUNT(*) AS TOTAL_FOLLOWUPS
FROM BENEFICIARY_FOLLOWUPS
GROUP BY FOLLOWUP_STATUS
ORDER BY FOLLOWUP_STATUS;

PROMPT ============================================================
PROMPT OPERATIONAL DATA POPULATION SUMMARY COMPLETED
PROMPT ============================================================