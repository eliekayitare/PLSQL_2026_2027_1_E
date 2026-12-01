-- ============================================================================
-- PACKAGE : reg_constants_pkg
-- Purpose : Centralized constants for all business rules (R1-R10), grade
--           boundaries, score validation, GPA formulas, tuition rates,
--           status labels, and log action names.
-- Public  : All c_* constants listed below (specification-only package).
-- Author  : Charles IRADUKUNDA | ID: 20252SEN115
-- ============================================================================

CREATE OR REPLACE PACKAGE reg_constants_pkg AS

    -- ------------------------------------------------------------------------
    -- Letter Grade Lower Bounds & Pass Mark (Rule R6)
    -- ------------------------------------------------------------------------
    c_grade_a_min       CONSTANT NUMBER(5,2) := 90;
    c_grade_b_min       CONSTANT NUMBER(5,2) := 80;
    c_grade_c_min       CONSTANT NUMBER(5,2) := 70;
    c_grade_d_min       CONSTANT NUMBER(5,2) := 60;
    c_pass_mark         CONSTANT NUMBER(5,2) := 60;

    -- Letter Grade Labels
    c_grade_a           CONSTANT VARCHAR2(1) := 'A';
    c_grade_b           CONSTANT VARCHAR2(1) := 'B';
    c_grade_c           CONSTANT VARCHAR2(1) := 'C';
    c_grade_d           CONSTANT VARCHAR2(1) := 'D';
    c_grade_f           CONSTANT VARCHAR2(1) := 'F';

    -- ------------------------------------------------------------------------
    -- Score Range and Rounding Step (Rule R5)
    -- ------------------------------------------------------------------------
    c_min_score         CONSTANT NUMBER(5,2) := 0;
    c_max_score         CONSTANT NUMBER(5,2) := 100;
    c_score_round_step  CONSTANT NUMBER(3,1) := 0.5;

    -- ------------------------------------------------------------------------
    -- GPA Formula & 500-Level Course Threshold (Rules R4 & R7)
    -- ------------------------------------------------------------------------
    c_gpa_divisor       CONSTANT NUMBER(4,2) := 25;
    c_max_gpa           CONSTANT NUMBER(3,2) := 4.00;
    c_min_gpa_500_level CONSTANT NUMBER(3,2) := 3.00;
    c_upper_level_code  CONSTANT VARCHAR2(3) := '5'; -- or course number >= 500

    -- ------------------------------------------------------------------------
    -- Tuition Rate (Rule R10)
    -- ------------------------------------------------------------------------
    c_tuition_per_credit CONSTANT NUMBER(10,2) := 150000;
    c_currency_prefix    CONSTANT VARCHAR2(5)   := 'RWF ';

    -- ------------------------------------------------------------------------
    -- Student & Enrollment Status Values (Rules R1 & R3)
    -- ------------------------------------------------------------------------
    c_status_active     CONSTANT VARCHAR2(20) := 'Active';

    -- ------------------------------------------------------------------------
    -- REGISTRAR_LOG Action Names (Rule R8 & Phase 0.1)
    -- ------------------------------------------------------------------------
    c_log_enroll          CONSTANT VARCHAR2(30) := 'ENROLL';
    c_log_enroll_rejected CONSTANT VARCHAR2(30) := 'ENROLL_REJECTED';
    c_log_score           CONSTANT VARCHAR2(30) := 'SCORE';
    c_log_score_rejected  CONSTANT VARCHAR2(30) := 'SCORE_REJECTED';
    c_log_gpa_update      CONSTANT VARCHAR2(30) := 'GPA_UPDATE';

END reg_constants_pkg;
/

SHOW ERRORS PACKAGE reg_constants_pkg;
 -- ============================================================================
-- PACKAGE : reg_constants_pkg
-- Purpose : Centralized constants for all business rules (R1-R10), grade
--           boundaries, score validation, GPA formulas, tuition rates,
--           status labels, and log action names.
-- Public  : All c_* constants listed below (specification-only package).
-- Author  : [Your Name] | ID: [Your ID]
-- ============================================================================

CREATE OR REPLACE PACKAGE reg_constants_pkg AS

    -- ------------------------------------------------------------------------
    -- Letter Grade Lower Bounds & Pass Mark (Rule R6)
    -- ------------------------------------------------------------------------
    c_grade_a_min       CONSTANT NUMBER(5,2) := 90;
    c_grade_b_min       CONSTANT NUMBER(5,2) := 80;
    c_grade_c_min       CONSTANT NUMBER(5,2) := 70;
    c_grade_d_min       CONSTANT NUMBER(5,2) := 60;
    c_pass_mark         CONSTANT NUMBER(5,2) := 60;

    -- Letter Grade Labels
    c_grade_a           CONSTANT VARCHAR2(1) := 'A';
    c_grade_b           CONSTANT VARCHAR2(1) := 'B';
    c_grade_c           CONSTANT VARCHAR2(1) := 'C';
    c_grade_d           CONSTANT VARCHAR2(1) := 'D';
    c_grade_f           CONSTANT VARCHAR2(1) := 'F';

    -- ------------------------------------------------------------------------
    -- Score Range and Rounding Step (Rule R5)
    -- ------------------------------------------------------------------------
    c_min_score         CONSTANT NUMBER(5,2) := 0;
    c_max_score         CONSTANT NUMBER(5,2) := 100;
    c_score_round_step  CONSTANT NUMBER(3,1) := 0.5;

    -- ------------------------------------------------------------------------
    -- GPA Formula & 500-Level Course Threshold (Rules R4 & R7)
    -- ------------------------------------------------------------------------
    c_gpa_divisor       CONSTANT NUMBER(4,2) := 25;
    c_max_gpa           CONSTANT NUMBER(3,2) := 4.00;
    c_min_gpa_500_level CONSTANT NUMBER(3,2) := 3.00;
    c_upper_level_code  CONSTANT VARCHAR2(3) := '5'; -- or course number >= 500

    -- ------------------------------------------------------------------------
    -- Tuition Rate (Rule R10)
    -- ------------------------------------------------------------------------
    c_tuition_per_credit CONSTANT NUMBER(10,2) := 150000;
    c_currency_prefix    CONSTANT VARCHAR2(5)   := 'RWF ';

    -- ------------------------------------------------------------------------
    -- Student & Enrollment Status Values (Rules R1 & R3)
    -- ------------------------------------------------------------------------
    c_status_active     CONSTANT VARCHAR2(20) := 'Active';

    -- ------------------------------------------------------------------------
    -- REGISTRAR_LOG Action Names (Rule R8 & Phase 0.1)
    -- ------------------------------------------------------------------------
    c_log_enroll          CONSTANT VARCHAR2(30) := 'ENROLL';
    c_log_enroll_rejected CONSTANT VARCHAR2(30) := 'ENROLL_REJECTED';
    c_log_score           CONSTANT VARCHAR2(30) := 'SCORE';
    c_log_score_rejected  CONSTANT VARCHAR2(30) := 'SCORE_REJECTED';
    c_log_gpa_update      CONSTANT VARCHAR2(30) := 'GPA_UPDATE';

END reg_constants_pkg;
/

SHOW ERRORS PACKAGE reg_constants_pkg;
