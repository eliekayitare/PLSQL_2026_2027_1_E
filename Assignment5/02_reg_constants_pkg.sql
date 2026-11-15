-- ============================================================================
-- PACKAGE   : reg_constants_pkg
-- PHASE     : Phase 1 - Central Constants Package (Specification Only)
-- COURSE    : INSY 8311 - Database Development with PL/SQL
-- AUTHOR    : Ineza Daniella | ID: 26897
-- TARGET    : Oracle Database 21c XE (PDB: XEPDB1 / Schema: LECTURER)
-- PURPOSE   : Central repository for all system-wide fixed values, thresholds,
--             rates, status literals, and audit actions (Rules R1 to R10).
--             Contains specification only (no body required or permitted).
-- ============================================================================

SET DEFINE OFF;
SET SERVEROUTPUT ON SIZE UNLIMITED;

CREATE OR REPLACE PACKAGE reg_constants_pkg AS
    -- ========================================================================
    -- Grade Boundaries and Passing Threshold (Rule R6)
    -- ========================================================================
    c_grade_a_min               CONSTANT NUMBER := 90;
    c_grade_b_min               CONSTANT NUMBER := 80;
    c_grade_c_min               CONSTANT NUMBER := 70;
    c_grade_d_min               CONSTANT NUMBER := 60;
    c_pass_mark                 CONSTANT NUMBER := 60;

    -- ========================================================================
    -- Score Boundaries and Rounding Step (Rule R5)
    -- ========================================================================
    c_min_score                 CONSTANT NUMBER := 0;
    c_max_score                 CONSTANT NUMBER := 100;
    c_round_step                CONSTANT NUMBER := 0.5;

    -- ========================================================================
    -- GPA Calculation Formula and Thresholds (Rules R4 and R7)
    -- GPA = average score / 25, capped at 4.00; 500-level courses require >= 3.00
    -- ========================================================================
    c_gpa_divisor               CONSTANT NUMBER := 25;
    c_max_gpa                   CONSTANT NUMBER := 4.00;
    c_min_gpa_500               CONSTANT NUMBER := 3.00;

    -- ========================================================================
    -- Tuition Rate per Credit Hour (Rule R10)
    -- Tuition = RWF 150,000 per credit for Active enrollments
    -- ========================================================================
    c_tuition_rate_per_credit   CONSTANT NUMBER := 150000;

    -- ========================================================================
    -- Status Literals (Rules R1, R3, R10)
    -- ========================================================================
    c_status_active             CONSTANT VARCHAR2(20) := 'Active';

    -- ========================================================================
    -- Audit Logging Action Codes (Rule R8)
    -- ========================================================================
    c_action_enroll             CONSTANT VARCHAR2(30) := 'ENROLL';
    c_action_enroll_rejected    CONSTANT VARCHAR2(30) := 'ENROLL_REJECTED';
    c_action_score              CONSTANT VARCHAR2(30) := 'SCORE';
    c_action_score_rejected     CONSTANT VARCHAR2(30) := 'SCORE_REJECTED';
    c_action_gpa_update         CONSTANT VARCHAR2(30) := 'GPA_UPDATE';

END reg_constants_pkg;
/

-- Verify compilation status
SHOW ERRORS PACKAGE reg_constants_pkg;

COLUMN object_name FORMAT A20
COLUMN object_type FORMAT A15
COLUMN status FORMAT A10
SELECT object_name, object_type, status
FROM user_objects
WHERE object_name = 'REG_CONSTANTS_PKG';
