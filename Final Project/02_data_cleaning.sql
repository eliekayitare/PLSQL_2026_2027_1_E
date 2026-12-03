
-- ============================================================
-- NANNYCONNECT RWANDA
-- REQUIREMENT 2: REAL DATA CLEANING AND LOADING
-- Dataset: Rwanda Labour Force Survey 2025

-- Source: STG_LFS_2025
-- Accepted records: LFS_2025_CLEAN
-- Rejected records: LFS_2025_REJECTED
-- Procedure: CLEAN_LFS_2025
-- ============================================================

SET SERVEROUTPUT ON;

-- ============================================================
-- 1. CREATE OR REPLACE THE CLEANING PROCEDURE
-- ============================================================

CREATE OR REPLACE PROCEDURE CLEAN_LFS_2025
AS
    v_total     NUMBER;
    v_accepted  NUMBER;
    v_rejected  NUMBER;
BEGIN
    -- Count all records received in staging
    SELECT COUNT(*)
    INTO v_total
    FROM STG_LFS_2025;

    -- Replace previous cleaning results
    DELETE FROM LFS_2025_CLEAN;
    DELETE FROM LFS_2025_REJECTED;

    -- Preserve duplicate records and their rejection reasons
    INSERT INTO LFS_2025_REJECTED (
        SOURCE_ROWID,
        PROVINCE, ID, CODE_UR, CODE_DIS, A01, A04,
        EN01, STATUS1, INDB05, EMPLOYED16, UR1, LFPR,
        MAIN_SECT, ATTAINED, AGE5, HHSIZE, USUALHRS,
        ISCO2DIGIT, ISIC2DIGITDIGIT, CASH, DISABLE, MIGRANT,
        REJECTION_REASON, REJECTED_AT
    )
    SELECT
        ROWIDTOCHAR(SOURCE_RID),
        PROVINCE, ID, CODE_UR, CODE_DIS, A01, A04,
        EN01, STATUS1, INDB05, EMPLOYED16, UR1, LFPR,
        MAIN_SECT, ATTAINED, AGE5, HHSIZE, USUALHRS,
        ISCO2DIGIT, ISIC2DIGITDIGIT, CASH, DISABLE, MIGRANT,
        'EXACT_DUPLICATE',
        SYSTIMESTAMP
    FROM (
        SELECT
            S.ROWID AS SOURCE_RID,
            S.*,
            ROW_NUMBER() OVER (
                PARTITION BY
                    PROVINCE, ID, CODE_UR, CODE_DIS, A01, A04,
                    EN01, STATUS1, INDB05, EMPLOYED16, UR1, LFPR,
                    MAIN_SECT, ATTAINED, AGE5, HHSIZE, USUALHRS,
                    ISCO2DIGIT, ISIC2DIGITDIGIT, CASH, DISABLE, MIGRANT
                ORDER BY S.ROWID
            ) AS RN
        FROM STG_LFS_2025 S
    )
    WHERE RN > 1;

    v_rejected := SQL%ROWCOUNT;

    -- Load one copy of each record into the clean table.
    -- Round CASH to the nearest whole RWF amount.
    INSERT INTO LFS_2025_CLEAN (
        PROVINCE, ID, CODE_UR, CODE_DIS, A01, A04,
        EN01, STATUS1, INDB05, EMPLOYED16, UR1, LFPR,
        MAIN_SECT, ATTAINED, AGE5, HHSIZE, USUALHRS,
        ISCO2DIGIT, ISIC2DIGITDIGIT, CASH, DISABLE, MIGRANT
    )
    SELECT
        PROVINCE, ID, CODE_UR, CODE_DIS, A01, A04,
        EN01, STATUS1, INDB05, EMPLOYED16, UR1, LFPR,
        MAIN_SECT, ATTAINED, AGE5, HHSIZE, USUALHRS,
        ISCO2DIGIT, ISIC2DIGITDIGIT,
        CASE
            WHEN CASH IS NOT NULL
             AND REGEXP_LIKE(TRIM(CASH), '^[0-9]+(\.[0-9]+)?$')
            THEN TO_CHAR(
                ROUND(TO_NUMBER(TRIM(CASH))),
                'FM9999999999999999999999999999990'
            )
            ELSE CASH
        END,
        DISABLE, MIGRANT
    FROM (
        SELECT
            S.*,
            ROW_NUMBER() OVER (
                PARTITION BY
                    PROVINCE, ID, CODE_UR, CODE_DIS, A01, A04,
                    EN01, STATUS1, INDB05, EMPLOYED16, UR1, LFPR,
                    MAIN_SECT, ATTAINED, AGE5, HHSIZE, USUALHRS,
                    ISCO2DIGIT, ISIC2DIGITDIGIT, CASH, DISABLE, MIGRANT
                ORDER BY S.ROWID
            ) AS RN
        FROM STG_LFS_2025 S
    )
    WHERE RN = 1;

    v_accepted := SQL%ROWCOUNT;

    -- Reconcile all staging records
    IF v_accepted + v_rejected <> v_total THEN
        RAISE_APPLICATION_ERROR(
            -20001,
            'Reconciliation failed. Staging records do not match processed records.'
        );
    END IF;

    DBMS_OUTPUT.PUT_LINE('====================================');
    DBMS_OUTPUT.PUT_LINE('LFS 2025 CLEANING REPORT');
    DBMS_OUTPUT.PUT_LINE('====================================');
    DBMS_OUTPUT.PUT_LINE('Staging records: ' || v_total);
    DBMS_OUTPUT.PUT_LINE('Accepted records: ' || v_accepted);
    DBMS_OUTPUT.PUT_LINE('Rejected records: ' || v_rejected);
    DBMS_OUTPUT.PUT_LINE('Total processed: ' || (v_accepted + v_rejected));
    DBMS_OUTPUT.PUT_LINE('Unaccounted records: 0');
    DBMS_OUTPUT.PUT_LINE('Rejection reasons:');
    DBMS_OUTPUT.PUT_LINE('EXACT_DUPLICATE: ' || v_rejected);
    DBMS_OUTPUT.PUT_LINE('CASH fractional values rounded to whole RWF.');
    DBMS_OUTPUT.PUT_LINE('RECONCILIATION: PASSED');

    COMMIT;

EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK;
        RAISE;
END CLEAN_LFS_2025;
/

-- ============================================================
-- 2. VERIFY PROCEDURE COMPILATION
-- ============================================================

SELECT
    OBJECT_NAME,
    STATUS
FROM USER_OBJECTS
WHERE OBJECT_NAME = 'CLEAN_LFS_2025'
  AND OBJECT_TYPE = 'PROCEDURE';

-- ============================================================
-- 3. LOADED AND REJECTED RECORD SUMMARY
-- Read-only report: does not change any table.
-- ============================================================

SELECT 'RAW STAGING' AS CATEGORY,
       COUNT(*) AS RECORD_COUNT
FROM STG_LFS_2025

UNION ALL

SELECT 'ACCEPTED / CLEAN',
       COUNT(*)
FROM LFS_2025_CLEAN

UNION ALL

SELECT 'REJECTED',
       COUNT(*)
FROM LFS_2025_REJECTED;

-- ============================================================
-- 4. REJECTION REASONS REPORT
-- ============================================================

SELECT
    REJECTION_REASON,
    COUNT(*) AS REJECTED_RECORDS
FROM LFS_2025_REJECTED
GROUP BY REJECTION_REASON
ORDER BY REJECTION_REASON;

-- ============================================================
-- 5. RECONCILIATION REPORT
-- ============================================================

SELECT
    (SELECT COUNT(*) FROM STG_LFS_2025) AS STAGING_RECORDS,
    (SELECT COUNT(*) FROM LFS_2025_CLEAN) AS ACCEPTED_RECORDS,
    (SELECT COUNT(*) FROM LFS_2025_REJECTED) AS REJECTED_RECORDS,
    (SELECT COUNT(*) FROM LFS_2025_CLEAN)
      + (SELECT COUNT(*) FROM LFS_2025_REJECTED) AS PROCESSED_RECORDS,
    (SELECT COUNT(*) FROM STG_LFS_2025)
      - (SELECT COUNT(*) FROM LFS_2025_CLEAN)
      - (SELECT COUNT(*) FROM LFS_2025_REJECTED) AS UNACCOUNTED_RECORDS
FROM DUAL;

-- ============================================================
-- END OF REQUIREMENT 2 DATA CLEANING SCRIPT
-- ============================================================
