-- ============================================================================
-- SCRIPT  : 02_reg_constants_pkg.sql
-- PURPOSE : Phase 1 - Global Constants Package Specification
-- AUTHOR  : Dufitimana Arsene Johnkelly | ID: 20251SEN009
-- ============================================================================

SET DEFINE OFF;
SET SERVEROUTPUT ON SIZE UNLIMITED;
SET LINESIZE 200;

-- ===========================================
-- PACKAGE : reg_constants_pkg
-- Purpose : centralized constants for all AUCA Registrar Module rules (R1-R10)
-- Public  : c_grade_a_min, c_grade_b_min, c_grade_c_min, c_grade_d_min,
--           c_pass_mark, c_grade_a..c_grade_f, c_min_score, c_max_score,
--           c_score_step, c_gpa_divisor, c_gpa_max, c_min_gpa_500level,
--           c_high_level_digit, c_tuition_per_credit, c_currency_code,
--           c_student_active, c_enrollment_active,
--           c_log_enroll, c_log_enroll_rejected, c_log_score,
--           c_log_score_rejected, c_log_gpa_update
-- Author  : Dufitimana Arsene Johnkelly | ID: 20251SEN009
-- ===========================================
CREATE OR REPLACE PACKAGE reg_constants_pkg AS

    -- Rule R6: Letter grade lower bounds and pass mark
    c_grade_a_min      CONSTANT NUMBER      := 90;
    c_grade_b_min      CONSTANT NUMBER      := 80;
    c_grade_c_min      CONSTANT NUMBER      := 70;
    c_grade_d_min      CONSTANT NUMBER      := 60;
    c_pass_mark        CONSTANT NUMBER      := 60;

    c_grade_a          CONSTANT VARCHAR2(1) := 'A';
    c_grade_b          CONSTANT VARCHAR2(1) := 'B';
    c_grade_c          CONSTANT VARCHAR2(1) := 'C';
    c_grade_d          CONSTANT VARCHAR2(1) := 'D';
    c_grade_f          CONSTANT VARCHAR2(1) := 'F';

    -- Rule R5: Score range and rounding step (nearest 0.5)
    c_min_score        CONSTANT NUMBER      := 0;
    c_max_score        CONSTANT NUMBER      := 100;
    c_score_step       CONSTANT NUMBER      := 0.5;

    -- Rule R7 & R4: GPA calculation parameters and 500-level prerequisite
    c_gpa_divisor      CONSTANT NUMBER      := 25;
    c_gpa_max          CONSTANT NUMBER      := 4.00;
    c_min_gpa_500level CONSTANT NUMBER      := 3.00;
    c_high_level_digit CONSTANT VARCHAR2(1) := '5';

    -- Rule R10: Tuition rate per credit and currency prefix
    c_tuition_per_credit CONSTANT NUMBER      := 150000;
    c_currency_code      CONSTANT VARCHAR2(3) := 'RWF';

    -- Rule R1 & R3: Status values used by the module
    c_student_active    CONSTANT VARCHAR2(20) := 'Active';
    c_enrollment_active CONSTANT VARCHAR2(20) := 'Active';

    -- Rule R8: Audit log action names
    c_log_enroll          CONSTANT VARCHAR2(30) := 'ENROLL';
    c_log_enroll_rejected CONSTANT VARCHAR2(30) := 'ENROLL_REJECTED';
    c_log_score           CONSTANT VARCHAR2(30) := 'SCORE';
    c_log_score_rejected  CONSTANT VARCHAR2(30) := 'SCORE_REJECTED';
    c_log_gpa_update      CONSTANT VARCHAR2(30) := 'GPA_UPDATE';

END reg_constants_pkg;
/

SHOW ERRORS PACKAGE reg_constants_pkg;

-- Verification: Confirm package specification compiled cleanly with no body
SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_name = 'REG_CONSTANTS_PKG'
ORDER BY object_type;
