
-- =========================================================
-- PACKAGE : reg_constants_pkg
-- Purpose : Store all fixed constants used by Registrar
--           Module 2.0 in one central location.
-- Public  : Grade boundaries, pass mark, score range,
--           rounding step, GPA settings, tuition rate,
--           status values and log action names.
-- Author  : Umuhoza Chanisse
-- Student ID: 27769
-- =========================================================

CREATE OR REPLACE PACKAGE reg_constants_pkg AS

    -- -----------------------------------------------------
    -- 1. LETTER GRADE LOWER BOUNDS (R6)
    -- -----------------------------------------------------
    c_grade_a CONSTANT NUMBER := 90;
    c_grade_b CONSTANT NUMBER := 80;
    c_grade_c CONSTANT NUMBER := 70;
    c_grade_d CONSTANT NUMBER := 60;

    -- -----------------------------------------------------
    -- 2. PASS MARK
    -- -----------------------------------------------------
    c_pass_mark CONSTANT NUMBER := 60;

    -- -----------------------------------------------------
    -- 3. SCORE RANGE AND ROUNDING STEP (R5)
    -- -----------------------------------------------------
    c_score_min CONSTANT NUMBER := 0;
    c_score_max CONSTANT NUMBER := 100;
    c_rounding_step CONSTANT NUMBER := 0.5;

    -- -----------------------------------------------------
    -- 4. GPA SETTINGS (R7)
    -- -----------------------------------------------------
    c_gpa_divisor CONSTANT NUMBER := 25;
    c_gpa_max CONSTANT NUMBER := 4;
    c_min_gpa_500 CONSTANT NUMBER := 3.0;

    -- -----------------------------------------------------
    -- 5. TUITION RATE (R10)
    -- -----------------------------------------------------
    c_tuition_per_credit CONSTANT NUMBER := 150000;

    -- -----------------------------------------------------
    -- 6. STUDENT AND ENROLLMENT STATUS VALUES
    -- -----------------------------------------------------
    c_student_status_active CONSTANT VARCHAR2(20) := 'Active';
    c_enrollment_status_active CONSTANT VARCHAR2(20) := 'Active';

    -- -----------------------------------------------------
    -- 7. REGISTRAR LOG ACTION NAMES
    -- -----------------------------------------------------
    c_log_enroll CONSTANT VARCHAR2(30) := 'ENROLL';
    c_log_enroll_rejected CONSTANT VARCHAR2(30) := 'ENROLL_REJECTED';
    c_log_score CONSTANT VARCHAR2(30) := 'SCORE';
    c_log_score_rejected CONSTANT VARCHAR2(30) := 'SCORE_REJECTED';
    c_log_gpa_update CONSTANT VARCHAR2(30) := 'GPA_UPDATE';

END reg_constants_pkg;
/

-- =========================================================
-- PHASE 1 VERIFICATION
-- =========================================================

SELECT OBJECT_NAME,
       OBJECT_TYPE,
       STATUS
FROM USER_OBJECTS
WHERE OBJECT_NAME = 'REG_CONSTANTS_PKG';

-- Verify that only the package specification exists.
SELECT OBJECT_NAME,
       OBJECT_TYPE
FROM USER_OBJECTS
WHERE OBJECT_NAME = 'REG_CONSTANTS_PKG';

-- Display package specification source.
SELECT LINE, TEXT
FROM USER_SOURCE
WHERE NAME = 'REG_CONSTANTS_PKG'
  AND TYPE = 'PACKAGE'
ORDER BY LINE;
