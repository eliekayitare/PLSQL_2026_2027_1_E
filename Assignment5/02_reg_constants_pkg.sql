-- =====================================================================
-- FILE   : 02_reg_constants_pkg.sql
-- PHASE  : 1 - reg_constants_pkg (10 pts)
-- AUTHOR : Hornella Murerwa | ID: 28229
-- COURSE : INSY 8311 - Database Development with PL/SQL
-- =====================================================================
-- Specification-only package holding every fixed value of the module
-- as a CONSTANT.  No body is created because this package contains
-- only constants (no procedures, no functions to implement).
-- =====================================================================

SET SERVEROUTPUT ON SIZE UNLIMITED

CREATE OR REPLACE PACKAGE reg_constants_pkg AS
    -- ==========================================================
    -- PACKAGE : reg_constants_pkg
    -- Purpose : Central store of every fixed value used by the
    --           Registrar Module 2.0.  Every other package reads
    --           its magic numbers and status strings from here.
    -- Public  : Only constants (c_*).
    -- Author  : Hornella Murerwa | ID: 28229
    -- ==========================================================

    ---------------- Letter-grade boundaries (R6) ----------------
    c_grade_a_min   CONSTANT NUMBER := 90;
    c_grade_b_min   CONSTANT NUMBER := 80;
    c_grade_c_min   CONSTANT NUMBER := 70;
    c_grade_d_min   CONSTANT NUMBER := 60;
    c_pass_mark     CONSTANT NUMBER := 60;  -- same as grade D minimum

    ---------------- Score range and rounding (R5) ---------------
    c_score_min     CONSTANT NUMBER := 0;
    c_score_max     CONSTANT NUMBER := 100;
    c_round_step    CONSTANT NUMBER := 0.5;

    ---------------- GPA (R7) ------------------------------------
    c_gpa_divisor   CONSTANT NUMBER := 25;
    c_gpa_max       CONSTANT NUMBER := 4;
    c_gpa_min_500   CONSTANT NUMBER := 3.0;  -- 500-level pre-req (R4)

    ---------------- Tuition (R10) -------------------------------
    c_tuition_rate  CONSTANT NUMBER := 150000;  -- RWF per credit

    ---------------- Status values used by the module ------------
    c_status_active   CONSTANT VARCHAR2(10) := 'Active';
    c_enrol_active    CONSTANT VARCHAR2(10) := 'Active';

    ---------------- Log action names (R8) -----------------------
    c_act_enroll           CONSTANT VARCHAR2(20) := 'ENROLL';
    c_act_enroll_rejected  CONSTANT VARCHAR2(20) := 'ENROLL_REJECTED';
    c_act_score            CONSTANT VARCHAR2(20) := 'SCORE';
    c_act_score_rejected   CONSTANT VARCHAR2(20) := 'SCORE_REJECTED';
    c_act_gpa_update       CONSTANT VARCHAR2(20) := 'GPA_UPDATE';

END reg_constants_pkg;
/

SHOW ERRORS

PROMPT ==========================================================
PROMPT  reg_constants_pkg should now be VALID (specification only).
PROMPT ==========================================================

COLUMN object_name FORMAT A22
COLUMN object_type FORMAT A14
COLUMN status      FORMAT A10

SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_name = 'REG_CONSTANTS_PKG';
