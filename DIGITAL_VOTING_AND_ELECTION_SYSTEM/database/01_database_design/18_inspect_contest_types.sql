
-- ============================================================
-- PROJECT: DIGITAL VOTING AND ELECTION SYSTEM
-- FILE: 15_inspect_contest_types.sql
-- PURPOSE: Inspect contest types and constraints
-- AUTHOR: Umuhoza Chanisse | ID: 27769
-- ============================================================

SET PAGESIZE 100
SET LINESIZE 220
SET FEEDBACK ON

PROMPT
PROMPT ==========================================
PROMPT 1. CONTESTS TABLE COLUMNS
PROMPT ==========================================

SELECT
    COLUMN_ID,
    COLUMN_NAME,
    DATA_TYPE,
    DATA_LENGTH,
    NULLABLE
FROM USER_TAB_COLUMNS
WHERE TABLE_NAME = 'CONTESTS'
ORDER BY COLUMN_ID;

PROMPT
PROMPT ==========================================
PROMPT 2. CONTESTS CHECK CONSTRAINTS
PROMPT ==========================================

SELECT
    CONSTRAINT_NAME,
    SEARCH_CONDITION,
    STATUS
FROM USER_CONSTRAINTS
WHERE TABLE_NAME = 'CONTESTS'
  AND CONSTRAINT_TYPE = 'C'
ORDER BY CONSTRAINT_NAME;

PROMPT
PROMPT ==========================================
PROMPT 3. CONTESTS UNIQUE CONSTRAINTS
PROMPT ==========================================

SELECT
    C.CONSTRAINT_NAME,
    CC.COLUMN_NAME,
    CC.POSITION,
    C.STATUS
FROM USER_CONSTRAINTS C
JOIN USER_CONS_COLUMNS CC
    ON C.CONSTRAINT_NAME = CC.CONSTRAINT_NAME
WHERE C.TABLE_NAME = 'CONTESTS'
  AND C.CONSTRAINT_TYPE = 'U'
ORDER BY C.CONSTRAINT_NAME, CC.POSITION;

PROMPT
PROMPT ==========================================
PROMPT 4. EXISTING CONTEST TRIGGERS
PROMPT ==========================================

SELECT
    TRIGGER_NAME,
    STATUS,
    TRIGGERING_EVENT
FROM USER_TRIGGERS
WHERE TABLE_NAME = 'CONTESTS'
ORDER BY TRIGGER_NAME;

