
    PROJECT: DIGITAL VOTING AND ELECTION SYSTEM
    FILE: 12_check_ballot_data.sql
    PURPOSE: Check existing ballot and contest records
             before extending the voting model.

    AUTHOR: Umuhoza Chanisse
    STUDENT ID: 27769





SET LINESIZE 150;
SET PAGESIZE 100;

PROMPT ========================================
PROMPT 1. EXISTING BALLOTS
PROMPT ========================================

SELECT COUNT(*) AS TOTAL_BALLOTS
FROM BALLOTS;

PROMPT ========================================
PROMPT 2. EXISTING BALLOT CHOICES
PROMPT ========================================

SELECT COUNT(*) AS TOTAL_BALLOT_CHOICES
FROM BALLOT_CHOICES;

PROMPT ========================================
PROMPT 3. EXISTING CONTESTS
PROMPT ========================================

SELECT COUNT(*) AS TOTAL_CONTESTS
FROM CONTESTS;

PROMPT ========================================
PROMPT 4. EXISTING CONTEST CANDIDATES
PROMPT ========================================

SELECT COUNT(*) AS TOTAL_CONTEST_CANDIDATES
FROM CONTEST_CANDIDATES;

PROMPT ========================================
PROMPT 5. EXISTING CANDIDATES
PROMPT ========================================

SELECT COUNT(*) AS TOTAL_CANDIDATES
FROM CANDIDATES;

