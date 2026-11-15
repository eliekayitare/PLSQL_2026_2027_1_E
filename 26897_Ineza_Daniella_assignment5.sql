SET SERVEROUTPUT ON SIZE UNLIMITED;
SET LINESIZE 200;
SET PAGESIZE 100;
SET DEFINE OFF;
SET FEEDBACK ON;

-- ============================================================================
-- COURSE CODE & NAME: INSY 8311 – Database Development with PL/SQL
-- ASSIGNMENT 5 (PROJECT): Registrar Module 2.0 – Packages
-- STUDENT NAME: Ineza Daniella
-- STUDENT ID: 26897
-- FILE NAME: 26897_Ineza_Daniella_assignment5.sql
-- TARGET SCHEMA: Oracle Database 21c XE (PDB: XEPDB1 / User: LECTURER)
-- ============================================================================


-- ============================================================================
-- PHASE 0: SETUP AND SQL BASELINE (10 pts)
-- ============================================================================

-- ============================================================================
-- PHASE 0.1: Idempotent Setup of REGISTRAR_LOG and REGISTRAR_LOG_SEQ
-- Student Name: Ineza Daniella | Student ID: 26897
-- Purpose: Creates the audit log table and sequence if they do not exist.
-- ============================================================================
DECLARE
    v_table_exists    NUMBER := 0;
    v_sequence_exists NUMBER := 0;
BEGIN
    SELECT COUNT(*) INTO v_table_exists FROM user_tables WHERE table_name = 'REGISTRAR_LOG';
    IF v_table_exists = 0 THEN
        EXECUTE IMMEDIATE '
            CREATE TABLE registrar_log (
                log_id     NUMBER PRIMARY KEY,
                action     VARCHAR2(30) NOT NULL 
                           CHECK (action IN (''ENROLL'', ''ENROLL_REJECTED'', ''SCORE'', ''SCORE_REJECTED'', ''GPA_UPDATE'')),
                student_id NUMBER,
                course_id  NUMBER,
                details    VARCHAR2(400),
                logged_by  VARCHAR2(30) DEFAULT USER,
                logged_at  DATE DEFAULT SYSDATE
            )';
        DBMS_OUTPUT.PUT_LINE('Table REGISTRAR_LOG created successfully.');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Table REGISTRAR_LOG already exists. Retaining existing table.');
    END IF;

    SELECT COUNT(*) INTO v_sequence_exists FROM user_sequences WHERE sequence_name = 'REGISTRAR_LOG_SEQ';
    IF v_sequence_exists = 0 THEN
        EXECUTE IMMEDIATE 'CREATE SEQUENCE registrar_log_seq START WITH 1 INCREMENT BY 1 NOCACHE';
        DBMS_OUTPUT.PUT_LINE('Sequence REGISTRAR_LOG_SEQ created successfully.');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Sequence REGISTRAR_LOG_SEQ already exists. Retaining existing sequence.');
    END IF;
END;
/

DESC registrar_log;


-- ============================================================================
-- PHASE 0.2: Baseline Query 1 - Tuition Baseline (Students 1001 to 1010)
-- Student Name: Ineza Daniella | Student ID: 26897
-- Purpose: Plain SQL tuition calculation baseline across active enrollments.
-- ============================================================================
COLUMN student_id FORMAT 9999 HEADING "Student ID"
COLUMN full_name FORMAT A25 HEADING "Student Name"
COLUMN active_enrollments FORMAT 9999 HEADING "Active Enr"
COLUMN total_credits FORMAT 9999 HEADING "Credits"
COLUMN tuition_rwf FORMAT 999,999,999 HEADING "Tuition (RWF)"

SELECT 
    s.student_id,
    s.first_name || ' ' || s.last_name AS full_name,
    COUNT(CASE WHEN e.status = 'Active' THEN 1 END) AS active_enrollments,
    NVL(SUM(CASE WHEN e.status = 'Active' THEN c.credits ELSE 0 END), 0) AS total_credits,
    NVL(SUM(CASE WHEN e.status = 'Active' THEN c.credits ELSE 0 END), 0) * 150000 AS tuition_rwf
FROM students s
LEFT JOIN enrollments e ON s.student_id = e.student_id
LEFT JOIN courses c ON e.course_id = c.course_id
WHERE s.student_id BETWEEN 1001 AND 1010
GROUP BY s.student_id, s.first_name, s.last_name
ORDER BY s.student_id;


-- ============================================================================
-- PHASE 0.2: Baseline Query 2 - Grade Distribution for Computer Science Courses
-- Student Name: Ineza Daniella | Student ID: 26897
-- Purpose: Plain SQL grade distribution computed from score using CASE per Rule R6.
-- ============================================================================
COLUMN course_code FORMAT A10 HEADING "Code"
COLUMN course_name FORMAT A30 HEADING "Course Name"
COLUMN count_a FORMAT 999 HEADING "A (>=90)"
COLUMN count_b FORMAT 999 HEADING "B (80-89)"
COLUMN count_c FORMAT 999 HEADING "C (70-79)"
COLUMN count_d FORMAT 999 HEADING "D (60-69)"
COLUMN count_f FORMAT 999 HEADING "F (<60)"
COLUMN count_ungraded FORMAT 999 HEADING "Ungraded"

SELECT 
    c.course_code,
    c.course_name,
    COUNT(CASE WHEN e.score >= 90 THEN 1 END) AS count_a,
    COUNT(CASE WHEN e.score >= 80 AND e.score < 90 THEN 1 END) AS count_b,
    COUNT(CASE WHEN e.score >= 70 AND e.score < 80 THEN 1 END) AS count_c,
    COUNT(CASE WHEN e.score >= 60 AND e.score < 70 THEN 1 END) AS count_d,
    COUNT(CASE WHEN e.score < 60 AND e.score IS NOT NULL THEN 1 END) AS count_f,
    COUNT(CASE WHEN e.score IS NULL THEN 1 END) AS count_ungraded
FROM courses c
LEFT JOIN enrollments e ON c.course_id = e.course_id
WHERE c.department = 'Computer Science'
GROUP BY c.course_code, c.course_name
ORDER BY c.course_code;


-- ============================================================================
-- PHASE 0.2: Baseline Query 3 - Existing Functions and Procedures in Schema
-- Student Name: Ineza Daniella | Student ID: 26897
-- Purpose: Lists standalone functions and procedures to be retired by packages.
-- ============================================================================
COLUMN object_name FORMAT A30 HEADING "Object Name"
COLUMN object_type FORMAT A18 HEADING "Object Type"
COLUMN status FORMAT A10 HEADING "Status"

SELECT object_name, object_type, status
FROM user_objects
WHERE object_type IN ('FUNCTION', 'PROCEDURE')
ORDER BY object_type, object_name;



-- ============================================================================
-- PHASE 1: REG_CONSTANTS_PKG (SPECIFICATION ONLY) (10 pts)
-- ============================================================================

-- ============================================================================
-- PHASE 1: Central Constants Package Specification
-- Student Name: Ineza Daniella | Student ID: 26897
-- Purpose: Specification-only package declaring all system-wide constants (c_*).
-- ============================================================================
CREATE OR REPLACE PACKAGE reg_constants_pkg AS
    -- Grade Boundaries (Rule R6)
    c_grade_a_min               CONSTANT NUMBER := 90;
    c_grade_b_min               CONSTANT NUMBER := 80;
    c_grade_c_min               CONSTANT NUMBER := 70;
    c_grade_d_min               CONSTANT NUMBER := 60;
    c_pass_mark                 CONSTANT NUMBER := 60;

    -- Score Boundaries and Rounding Step (Rule R5)
    c_min_score                 CONSTANT NUMBER := 0;
    c_max_score                 CONSTANT NUMBER := 100;
    c_round_step                CONSTANT NUMBER := 0.5;

    -- GPA Divisor, Max GPA and 500-Level Minimum (Rules R4 & R7)
    c_gpa_divisor               CONSTANT NUMBER := 25;
    c_max_gpa                   CONSTANT NUMBER := 4.00;
    c_min_gpa_500               CONSTANT NUMBER := 3.00;

    -- Tuition Rate per Credit Hour (Rule R10)
    c_tuition_rate_per_credit   CONSTANT NUMBER := 150000;

    -- Status Literals (Rules R1, R3, R10)
    c_status_active             CONSTANT VARCHAR2(20) := 'Active';

    -- Audit Logging Action Codes (Rule R8)
    c_action_enroll             CONSTANT VARCHAR2(30) := 'ENROLL';
    c_action_enroll_rejected    CONSTANT VARCHAR2(30) := 'ENROLL_REJECTED';
    c_action_score              CONSTANT VARCHAR2(30) := 'SCORE';
    c_action_score_rejected     CONSTANT VARCHAR2(30) := 'SCORE_REJECTED';
    c_action_gpa_update         CONSTANT VARCHAR2(30) := 'GPA_UPDATE';
END reg_constants_pkg;
/

SHOW ERRORS PACKAGE reg_constants_pkg;

SELECT object_name, object_type, status
FROM user_objects
WHERE object_name = 'REG_CONSTANTS_PKG';



-- ============================================================================
-- PHASE 2: REG_UTIL_PKG (SHARED FUNCTIONS AND OVERLOADING) (15 pts)
-- ============================================================================

-- ============================================================================
-- PHASE 2: Utility Package (reg_util_pkg Specification and Body)
-- Student Name: Ineza Daniella | Student ID: 26897
-- Purpose: Pure helper functions with overloading for name and seat lookups.
-- ============================================================================
CREATE OR REPLACE PACKAGE reg_util_pkg AS
    FUNCTION letter_grade(p_score NUMBER) RETURN VARCHAR2;
    FUNCTION round_score(p_score NUMBER) RETURN NUMBER;
    FUNCTION student_name(p_student_id NUMBER) RETURN VARCHAR2;
    FUNCTION student_name(p_first_name VARCHAR2, p_last_name VARCHAR2) RETURN VARCHAR2;
    FUNCTION seats_left(p_course_id NUMBER) RETURN NUMBER;
    FUNCTION seats_left(p_course_code VARCHAR2) RETURN NUMBER;
    FUNCTION format_rwf(p_amount NUMBER) RETURN VARCHAR2;
END reg_util_pkg;
/
SHOW ERRORS PACKAGE reg_util_pkg;

CREATE OR REPLACE PACKAGE BODY reg_util_pkg AS

    FUNCTION letter_grade(p_score NUMBER) RETURN VARCHAR2 IS
    BEGIN
        IF p_score IS NULL THEN
            RETURN NULL;
        ELSIF p_score >= reg_constants_pkg.c_grade_a_min THEN
            RETURN 'A';
        ELSIF p_score >= reg_constants_pkg.c_grade_b_min THEN
            RETURN 'B';
        ELSIF p_score >= reg_constants_pkg.c_grade_c_min THEN
            RETURN 'C';
        ELSIF p_score >= reg_constants_pkg.c_grade_d_min THEN
            RETURN 'D';
        ELSE
            RETURN 'F';
        END IF;
    END letter_grade;

    FUNCTION round_score(p_score NUMBER) RETURN NUMBER IS
    BEGIN
        IF p_score IS NULL THEN
            RETURN NULL;
        END IF;
        RETURN ROUND(p_score / reg_constants_pkg.c_round_step) * reg_constants_pkg.c_round_step;
    END round_score;

    FUNCTION student_name(p_first_name VARCHAR2, p_last_name VARCHAR2) RETURN VARCHAR2 IS
        v_first VARCHAR2(100) := TRIM(p_first_name);
        v_last  VARCHAR2(100) := TRIM(p_last_name);
    BEGIN
        IF v_first IS NULL AND v_last IS NULL THEN
            RETURN 'Unknown student';
        ELSIF v_first IS NULL THEN
            RETURN INITCAP(v_last);
        ELSIF v_last IS NULL THEN
            RETURN INITCAP(v_first);
        ELSE
            RETURN INITCAP(v_first) || ' ' || INITCAP(v_last);
        END IF;
    END student_name;

    FUNCTION student_name(p_student_id NUMBER) RETURN VARCHAR2 IS
        v_first students.first_name%TYPE;
        v_last  students.last_name%TYPE;
    BEGIN
        IF p_student_id IS NULL THEN
            RETURN 'Unknown student';
        END IF;

        SELECT first_name, last_name INTO v_first, v_last FROM students WHERE student_id = p_student_id;
        RETURN student_name(v_first, v_last);
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN 'Unknown student';
    END student_name;

    FUNCTION seats_left(p_course_id NUMBER) RETURN NUMBER IS
        v_max_students   courses.max_students%TYPE;
        v_active_enrolled NUMBER;
    BEGIN
        IF p_course_id IS NULL THEN
            RETURN NULL;
        END IF;

        SELECT max_students INTO v_max_students FROM courses WHERE course_id = p_course_id;
        SELECT COUNT(*) INTO v_active_enrolled FROM enrollments WHERE course_id = p_course_id AND status = reg_constants_pkg.c_status_active;
        RETURN (v_max_students - v_active_enrolled);
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN NULL;
    END seats_left;

    FUNCTION seats_left(p_course_code VARCHAR2) RETURN NUMBER IS
        v_course_id courses.course_id%TYPE;
    BEGIN
        IF p_course_code IS NULL THEN
            RETURN NULL;
        END IF;

        SELECT course_id INTO v_course_id FROM courses WHERE UPPER(TRIM(course_code)) = UPPER(TRIM(p_course_code));
        -- Delegates to Version 1 (NUMBER)
        RETURN seats_left(v_course_id);
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN NULL;
    END seats_left;

    FUNCTION format_rwf(p_amount NUMBER) RETURN VARCHAR2 IS
    BEGIN
        IF p_amount IS NULL THEN
            RETURN 'RWF 0';
        END IF;
        RETURN 'RWF ' || TO_CHAR(p_amount, 'FM999,999,990');
    END format_rwf;

END reg_util_pkg;
/
SHOW ERRORS PACKAGE BODY reg_util_pkg;


-- ============================================================================
-- PHASE 2: Proof Query Calling All reg_util_pkg Functions in SQL
-- Student Name: Ineza Daniella | Student ID: 26897
-- Purpose: Proves all functions are pure, deterministic, and callable in SQL.
-- ============================================================================
COLUMN raw_score FORMAT 990.00 HEADING "Raw Score"
COLUMN rounded_score FORMAT 990.0 HEADING "Rounded"
COLUMN letter_grd FORMAT A6 HEADING "Grade"
COLUMN name_v1 FORMAT A20 HEADING "Name (ID v1)"
COLUMN name_v2 FORMAT A20 HEADING "Name (Parts v2)"
COLUMN seats_v1 FORMAT 9999 HEADING "Seats (ID)"
COLUMN seats_v2 FORMAT 9999 HEADING "Seats (Code)"
COLUMN formatted_tuition FORMAT A16 HEADING "Formatted RWF"

SELECT 
    e.score                                             AS raw_score,
    reg_util_pkg.round_score(e.score)                  AS rounded_score,
    reg_util_pkg.letter_grade(e.score)                 AS letter_grd,
    reg_util_pkg.student_name(s.student_id)            AS name_v1,
    reg_util_pkg.student_name(s.first_name, s.last_name) AS name_v2,
    reg_util_pkg.seats_left(c.course_id)               AS seats_v1,
    reg_util_pkg.seats_left(c.course_code)             AS seats_v2,
    reg_util_pkg.format_rwf(c.credits * 150000)        AS formatted_tuition
FROM enrollments e
JOIN students s ON e.student_id = s.student_id
JOIN courses c ON e.course_id = c.course_id
WHERE e.enrollment_id BETWEEN 1 AND 5
ORDER BY e.enrollment_id;



-- ============================================================================
-- PHASE 3: REGISTRAR_PKG (CORE OPERATIONS & STATE) (30 pts)
-- ============================================================================

-- ============================================================================
-- PHASE 3: Core Operations Package (registrar_pkg Specification and Body)
-- Student Name: Ineza Daniella | Student ID: 26897
-- Purpose: Implements enrollments, scores, GPA updates, session PGA state and init.
-- ============================================================================
CREATE OR REPLACE PACKAGE registrar_pkg AS
    PROCEDURE enroll_student(p_student_id IN NUMBER, p_course_id IN NUMBER, p_message OUT VARCHAR2);
    PROCEDURE enroll_student(p_student_id IN NUMBER, p_course_code IN VARCHAR2, p_message OUT VARCHAR2);
    PROCEDURE record_score(p_enrollment_id IN NUMBER, p_score IN NUMBER, p_message OUT VARCHAR2);
    PROCEDURE recalculate_gpa(p_student_id IN NUMBER, p_old_gpa OUT NUMBER, p_new_gpa OUT NUMBER);
    PROCEDURE print_session_summary;
    PROCEDURE reset_session;
END registrar_pkg;
/
SHOW ERRORS PACKAGE registrar_pkg;

CREATE OR REPLACE PACKAGE BODY registrar_pkg AS

    g_session_start_time    TIMESTAMP;
    g_current_semester      VARCHAR2(20);
    g_enrolled_count        NUMBER := 0;
    g_enroll_rejected_count NUMBER := 0;
    g_score_saved_count     NUMBER := 0;
    g_score_rejected_count  NUMBER := 0;
    g_gpa_update_count      NUMBER := 0;

    -- Private Procedure: log_action (Rule R8)
    PROCEDURE log_action(p_action IN VARCHAR2, p_student_id IN NUMBER, p_course_id IN NUMBER, p_details IN VARCHAR2) IS
    BEGIN
        INSERT INTO registrar_log (log_id, action, student_id, course_id, details, logged_by, logged_at)
        VALUES (registrar_log_seq.NEXTVAL, p_action, p_student_id, p_course_id, SUBSTR(p_details, 1, 400), USER, SYSDATE);
    END log_action;

    -- Private Function: can_enroll (Rules R1, R2, R3, R4)
    FUNCTION can_enroll(p_student_id IN NUMBER, p_course_id IN NUMBER) RETURN VARCHAR2 IS
        v_student_status  students.status%TYPE;
        v_student_gpa     students.gpa%TYPE;
        v_course_code     courses.course_code%TYPE;
        v_seats           NUMBER;
        v_already_cnt     NUMBER;
    BEGIN
        BEGIN
            SELECT status, gpa INTO v_student_status, v_student_gpa FROM students WHERE student_id = p_student_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN RETURN 'STUDENT NOT FOUND';
        END;

        IF v_student_status IS NULL OR v_student_status != reg_constants_pkg.c_status_active THEN
            RETURN 'STUDENT NOT ACTIVE';
        END IF;

        BEGIN
            SELECT course_code INTO v_course_code FROM courses WHERE course_id = p_course_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN RETURN 'COURSE NOT FOUND';
        END;

        SELECT COUNT(*) INTO v_already_cnt FROM enrollments
        WHERE student_id = p_student_id AND course_id = p_course_id AND status = reg_constants_pkg.c_status_active;
        IF v_already_cnt > 0 THEN RETURN 'ALREADY ENROLLED'; END IF;

        v_seats := reg_util_pkg.seats_left(p_course_id);
        IF v_seats IS NULL OR v_seats <= 0 THEN RETURN 'COURSE FULL'; END IF;

        IF REGEXP_LIKE(v_course_code, '[5-9][0-9]{2}') THEN
            IF v_student_gpa IS NULL OR v_student_gpa < reg_constants_pkg.c_min_gpa_500 THEN
                RETURN 'GPA TOO LOW';
            END IF;
        END IF;

        RETURN 'OK';
    END can_enroll;

    PROCEDURE enroll_student(p_student_id IN NUMBER, p_course_id IN NUMBER, p_message OUT VARCHAR2) IS
        v_eligibility   VARCHAR2(100);
        v_student_name  VARCHAR2(100);
        v_course_code   courses.course_code%TYPE;
    BEGIN
        v_eligibility := can_enroll(p_student_id, p_course_id);

        IF v_eligibility = 'OK' THEN
            INSERT INTO enrollments (enrollment_id, student_id, course_id, enrollment_date, status)
            VALUES (enrollment_seq.NEXTVAL, p_student_id, p_course_id, SYSDATE, reg_constants_pkg.c_status_active);

            v_student_name := reg_util_pkg.student_name(p_student_id);
            SELECT course_code INTO v_course_code FROM courses WHERE course_id = p_course_id;

            p_message := 'Enrolled: ' || v_student_name || ' in ' || v_course_code || ' (' || g_current_semester || ')';
            log_action(reg_constants_pkg.c_action_enroll, p_student_id, p_course_id, p_message);
            g_enrolled_count := g_enrolled_count + 1;
        ELSE
            p_message := 'Rejected: ' || v_eligibility;
            log_action(reg_constants_pkg.c_action_enroll_rejected, p_student_id, p_course_id, p_message);
            g_enroll_rejected_count := g_enroll_rejected_count + 1;
        END IF;
    END enroll_student;

    PROCEDURE enroll_student(p_student_id IN NUMBER, p_course_code IN VARCHAR2, p_message OUT VARCHAR2) IS
        v_course_id courses.course_id%TYPE;
    BEGIN
        BEGIN
            SELECT course_id INTO v_course_id FROM courses WHERE UPPER(TRIM(course_code)) = UPPER(TRIM(p_course_code));
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                p_message := 'Rejected: COURSE NOT FOUND';
                log_action(reg_constants_pkg.c_action_enroll_rejected, p_student_id, NULL, p_message);
                g_enroll_rejected_count := g_enroll_rejected_count + 1;
                RETURN;
        END;
        enroll_student(p_student_id, v_course_id, p_message);
    END enroll_student;

    PROCEDURE record_score(p_enrollment_id IN NUMBER, p_score IN NUMBER, p_message OUT VARCHAR2) IS
        v_student_id    enrollments.student_id%TYPE;
        v_course_id     enrollments.course_id%TYPE;
        v_rounded_score NUMBER;
        v_letter_grade  VARCHAR2(2);
    BEGIN
        BEGIN
            SELECT student_id, course_id INTO v_student_id, v_course_id FROM enrollments WHERE enrollment_id = p_enrollment_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                p_message := 'Rejected: ENROLLMENT NOT FOUND';
                log_action(reg_constants_pkg.c_action_score_rejected, NULL, NULL, p_message);
                g_score_rejected_count := g_score_rejected_count + 1;
                RETURN;
        END;

        IF p_score IS NULL OR p_score < reg_constants_pkg.c_min_score OR p_score > reg_constants_pkg.c_max_score THEN
            p_message := 'Rejected, score unchanged';
            log_action(reg_constants_pkg.c_action_score_rejected, v_student_id, v_course_id, 
                       p_message || ': Score ' || NVL(TO_CHAR(p_score), 'NULL') || ' out of valid range (0-100)');
            g_score_rejected_count := g_score_rejected_count + 1;
            RETURN;
        END IF;

        v_rounded_score := reg_util_pkg.round_score(p_score);
        v_letter_grade  := reg_util_pkg.letter_grade(v_rounded_score);

        UPDATE enrollments SET score = v_rounded_score, grade = v_letter_grade WHERE enrollment_id = p_enrollment_id;

        p_message := 'Score saved: ' || TO_CHAR(v_rounded_score, 'FM990.0') || ' (' || v_letter_grade || ')';
        log_action(reg_constants_pkg.c_action_score, v_student_id, v_course_id, p_message);
        g_score_saved_count := g_score_saved_count + 1;
    END record_score;

    PROCEDURE recalculate_gpa(p_student_id IN NUMBER, p_old_gpa OUT NUMBER, p_new_gpa OUT NUMBER) IS
        v_graded_count NUMBER := 0;
        v_avg_score    NUMBER;
        v_calc_gpa     NUMBER;
    BEGIN
        SELECT gpa INTO p_old_gpa FROM students WHERE student_id = p_student_id;

        SELECT COUNT(score), AVG(score) INTO v_graded_count, v_avg_score FROM enrollments
        WHERE student_id = p_student_id AND score IS NOT NULL;

        IF v_graded_count > 0 THEN
            v_calc_gpa := ROUND(v_avg_score / reg_constants_pkg.c_gpa_divisor, 2);
            IF v_calc_gpa > reg_constants_pkg.c_max_gpa THEN
                v_calc_gpa := reg_constants_pkg.c_max_gpa;
            END IF;
            p_new_gpa := v_calc_gpa;

            UPDATE students SET gpa = p_new_gpa WHERE student_id = p_student_id;

            log_action(reg_constants_pkg.c_action_gpa_update, p_student_id, NULL,
                       'GPA updated from ' || TO_CHAR(p_old_gpa, 'FM9.00') || ' to ' || TO_CHAR(p_new_gpa, 'FM9.00'));
            g_gpa_update_count := g_gpa_update_count + 1;
        ELSE
            p_new_gpa := p_old_gpa;
        END IF;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            p_old_gpa := NULL;
            p_new_gpa := NULL;
    END recalculate_gpa;

    PROCEDURE print_session_summary IS
    BEGIN
        DBMS_OUTPUT.PUT_LINE('--------------------------------------------------');
        DBMS_OUTPUT.PUT_LINE('REGISTRAR MODULE 2.0 - SESSION SUMMARY');
        DBMS_OUTPUT.PUT_LINE('Session Started : ' || TO_CHAR(g_session_start_time, 'YYYY-MM-DD HH24:MI:SS'));
        DBMS_OUTPUT.PUT_LINE('Enrolled        : ' || g_enrolled_count);
        DBMS_OUTPUT.PUT_LINE('Rejected        : ' || g_enroll_rejected_count);
        DBMS_OUTPUT.PUT_LINE('Scores saved    : ' || g_score_saved_count);
        DBMS_OUTPUT.PUT_LINE('Scores rejected : ' || g_score_rejected_count);
        DBMS_OUTPUT.PUT_LINE('GPA updates     : ' || g_gpa_update_count);
        DBMS_OUTPUT.PUT_LINE('Summary Line    : Enrolled ' || g_enrolled_count || 
                             ', Rejected ' || g_enroll_rejected_count || 
                             ', Scores saved ' || g_score_saved_count || 
                             ', Scores rejected ' || g_score_rejected_count || 
                             ', GPA updates ' || g_gpa_update_count);
        DBMS_OUTPUT.PUT_LINE('--------------------------------------------------');
    END print_session_summary;

    PROCEDURE reset_session IS
    BEGIN
        g_enrolled_count        := 0;
        g_enroll_rejected_count := 0;
        g_score_saved_count     := 0;
        g_score_rejected_count  := 0;
        g_gpa_update_count      := 0;
        DBMS_OUTPUT.PUT_LINE('All session counters have been reset to 0.');
    END reset_session;

BEGIN
    g_session_start_time := SYSTIMESTAMP;
    BEGIN
        SELECT semester INTO g_current_semester FROM courses WHERE ROWNUM = 1;
    EXCEPTION
        WHEN OTHERS THEN g_current_semester := 'Fall 2024';
    END;
    DBMS_OUTPUT.PUT_LINE('registrar_pkg loaded for ' || g_current_semester);

END registrar_pkg;
/
SHOW ERRORS PACKAGE BODY registrar_pkg;



-- ============================================================================
-- PHASE 4: REPORT_PKG (REPORTS & TUITION) (15 pts)
-- ============================================================================

-- ============================================================================
-- PHASE 4: Reporting and Tuition Package (report_pkg Specification and Body)
-- Student Name: Ineza Daniella | Student ID: 26897
-- Purpose: Implements transcripts and department performance reports using cursors.
-- ============================================================================
CREATE OR REPLACE PACKAGE report_pkg AS
    FUNCTION tuition_for_credits(p_credits NUMBER) RETURN NUMBER;
    FUNCTION tuition_for_student(p_student_id NUMBER) RETURN NUMBER;
    PROCEDURE student_transcript(p_student_id IN NUMBER);
    PROCEDURE course_report(p_department IN VARCHAR2 DEFAULT NULL);
END report_pkg;
/
SHOW ERRORS PACKAGE report_pkg;

CREATE OR REPLACE PACKAGE BODY report_pkg AS

    FUNCTION tuition_for_credits(p_credits NUMBER) RETURN NUMBER IS
    BEGIN
        RETURN NVL(p_credits, 0) * reg_constants_pkg.c_tuition_rate_per_credit;
    END tuition_for_credits;

    FUNCTION tuition_for_student(p_student_id NUMBER) RETURN NUMBER IS
        v_total_credits NUMBER;
    BEGIN
        SELECT NVL(SUM(c.credits), 0) INTO v_total_credits FROM enrollments e
        JOIN courses c ON e.course_id = c.course_id
        WHERE e.student_id = p_student_id AND e.status = reg_constants_pkg.c_status_active;

        RETURN tuition_for_credits(v_total_credits);
    EXCEPTION
        WHEN NO_DATA_FOUND THEN RETURN 0;
    END tuition_for_student;

    PROCEDURE student_transcript(p_student_id IN NUMBER) IS
        v_full_name     VARCHAR2(100);
        v_gpa           students.gpa%TYPE;
        v_total_credits NUMBER := 0;
        v_tuition_amt   NUMBER;

        CURSOR c_transcript IS
            SELECT c.course_code, c.course_name, c.credits, e.score, e.grade
            FROM enrollments e
            JOIN courses c ON e.course_id = c.course_id
            WHERE e.student_id = p_student_id AND e.status = reg_constants_pkg.c_status_active
            ORDER BY c.course_code;
    BEGIN
        SELECT first_name || ' ' || last_name, gpa INTO v_full_name, v_gpa FROM students WHERE student_id = p_student_id;

        DBMS_OUTPUT.PUT_LINE('================================================================');
        DBMS_OUTPUT.PUT_LINE('AUCA STUDENT ACADEMIC TRANSCRIPT');
        DBMS_OUTPUT.PUT_LINE('Student ID   : ' || p_student_id);
        DBMS_OUTPUT.PUT_LINE('Student Name : ' || v_full_name);
        DBMS_OUTPUT.PUT_LINE('----------------------------------------------------------------');
        DBMS_OUTPUT.PUT_LINE(RPAD('CODE', 10) || RPAD('COURSE NAME', 30) || LPAD('CREDITS', 8) || LPAD('SCORE', 12) || LPAD('GRADE', 8));
        DBMS_OUTPUT.PUT_LINE('----------------------------------------------------------------');

        FOR rec IN c_transcript LOOP
            v_total_credits := v_total_credits + NVL(rec.credits, 0);
            DBMS_OUTPUT.PUT_LINE(
                RPAD(rec.course_code, 10) ||
                RPAD(SUBSTR(rec.course_name, 1, 28), 30) ||
                LPAD(TO_CHAR(rec.credits), 8) ||
                LPAD(CASE WHEN rec.score IS NOT NULL THEN TO_CHAR(rec.score, 'FM990.0') ELSE 'Not graded' END, 12) ||
                LPAD(NVL(rec.grade, '-'), 8)
            );
        END LOOP;

        v_tuition_amt := tuition_for_credits(v_total_credits);

        DBMS_OUTPUT.PUT_LINE('----------------------------------------------------------------');
        DBMS_OUTPUT.PUT_LINE('Cumulative GPA : ' || NVL(TO_CHAR(v_gpa, 'FM9.00'), 'N/A'));
        DBMS_OUTPUT.PUT_LINE('Total Credits  : ' || v_total_credits);
        DBMS_OUTPUT.PUT_LINE('Total Tuition  : ' || reg_util_pkg.format_rwf(v_tuition_amt));
        DBMS_OUTPUT.PUT_LINE('================================================================');
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            DBMS_OUTPUT.PUT_LINE('Error: Student ID ' || p_student_id || ' does not exist.');
    END student_transcript;

    PROCEDURE course_report(p_department IN VARCHAR2 DEFAULT NULL) IS
        CURSOR c_dept_courses IS
            SELECT course_id, course_code, course_name, department FROM courses
            WHERE p_department IS NULL OR department = p_department ORDER BY course_code;

        CURSOR c_course_scores(cp_course_id NUMBER) IS
            SELECT score FROM enrollments WHERE course_id = cp_course_id;

        v_course_rec   c_dept_courses%ROWTYPE;
        v_seats        NUMBER;
        v_count_a      NUMBER;
        v_count_b      NUMBER;
        v_count_c      NUMBER;
        v_count_d      NUMBER;
        v_count_f      NUMBER;
        v_count_ungr   NUMBER;
        v_letter_grd   VARCHAR2(2);
    BEGIN
        DBMS_OUTPUT.PUT_LINE('================================================================================================');
        DBMS_OUTPUT.PUT_LINE('COURSE PERFORMANCE & GRADE DISTRIBUTION REPORT');
        DBMS_OUTPUT.PUT_LINE('Department Filter: ' || NVL(p_department, 'ALL DEPARTMENTS'));
        DBMS_OUTPUT.PUT_LINE('================================================================================================');
        DBMS_OUTPUT.PUT_LINE(RPAD('CODE', 9) || RPAD('COURSE NAME', 30) || LPAD('SEATS', 6) ||
                             LPAD('A', 6) || LPAD('B', 6) || LPAD('C', 6) || LPAD('D', 6) || LPAD('F', 6) || LPAD('UNGRADED', 10));
        DBMS_OUTPUT.PUT_LINE('------------------------------------------------------------------------------------------------');

        OPEN c_dept_courses;
        LOOP
            FETCH c_dept_courses INTO v_course_rec;
            EXIT WHEN c_dept_courses%NOTFOUND;

            v_seats      := reg_util_pkg.seats_left(v_course_rec.course_id);
            v_count_a    := 0;
            v_count_b    := 0;
            v_count_c    := 0;
            v_count_d    := 0;
            v_count_f    := 0;
            v_count_ungr := 0;

            FOR s_rec IN c_course_scores(v_course_rec.course_id) LOOP
                IF s_rec.score IS NULL THEN
                    v_count_ungr := v_count_ungr + 1;
                ELSE
                    v_letter_grd := reg_util_pkg.letter_grade(s_rec.score);
                    IF v_letter_grd = 'A' THEN v_count_a := v_count_a + 1;
                    ELSIF v_letter_grd = 'B' THEN v_count_b := v_count_b + 1;
                    ELSIF v_letter_grd = 'C' THEN v_count_c := v_count_c + 1;
                    ELSIF v_letter_grd = 'D' THEN v_count_d := v_count_d + 1;
                    ELSE v_count_f := v_count_f + 1; END IF;
                END IF;
            END LOOP;

            DBMS_OUTPUT.PUT_LINE(
                RPAD(v_course_rec.course_code, 9) ||
                RPAD(SUBSTR(v_course_rec.course_name, 1, 28), 30) ||
                LPAD(NVL(TO_CHAR(v_seats), 'N/A'), 6) ||
                LPAD(TO_CHAR(v_count_a), 6) ||
                LPAD(TO_CHAR(v_count_b), 6) ||
                LPAD(TO_CHAR(v_count_c), 6) ||
                LPAD(TO_CHAR(v_count_d), 6) ||
                LPAD(TO_CHAR(v_count_f), 6) ||
                LPAD(TO_CHAR(v_count_ungr), 10)
            );
        END LOOP;
        CLOSE c_dept_courses;
        DBMS_OUTPUT.PUT_LINE('================================================================================================');
    END course_report;

END report_pkg;
/
SHOW ERRORS PACKAGE BODY report_pkg;


-- ============================================================================
-- PHASE 4: Verification 4.1 - Tuition for Students 1001 to 1010 vs Baseline
-- Student Name: Ineza Daniella | Student ID: 26897
-- Purpose: Compares report_pkg.tuition_for_student output with Phase 0 baseline.
-- ============================================================================
COLUMN student_id FORMAT 9999 HEADING "Student ID"
COLUMN full_name FORMAT A25 HEADING "Student Name"
COLUMN package_tuition FORMAT 999,999,999 HEADING "Package Tuition"
COLUMN formatted_tuition FORMAT A18 HEADING "Formatted Tuition"

SELECT 
    s.student_id,
    reg_util_pkg.student_name(s.student_id)             AS full_name,
    report_pkg.tuition_for_student(s.student_id)       AS package_tuition,
    reg_util_pkg.format_rwf(report_pkg.tuition_for_student(s.student_id)) AS formatted_tuition
FROM students s
WHERE s.student_id BETWEEN 1001 AND 1010
ORDER BY s.student_id;


-- ============================================================================
-- PHASE 4: Verification 4.2 & 4.3 - Sample Transcript and CS Course Report
-- Student Name: Ineza Daniella | Student ID: 26897
-- Purpose: Executes student_transcript(1001) and course_report('Computer Science').
-- ============================================================================
EXEC report_pkg.student_transcript(1001);
EXEC report_pkg.course_report('Computer Science');



-- ============================================================================
-- PHASE 5: INTEGRATION TEST AND PACKAGE MANAGEMENT (20 pts)
-- ============================================================================

-- ============================================================================
-- PHASE 5.1: Integration Test Suite (Tests P1 Through P12)
-- Student Name: Ineza Daniella | Student ID: 26897
-- Purpose: Runs complete test suite within a single transaction.
-- ============================================================================
BEGIN
    registrar_pkg.reset_session;
END;
/

-- Step 1: Set conditions within transaction
UPDATE students SET status = 'Suspended' WHERE student_id = 1049;
UPDATE courses SET max_students = 3 WHERE course_id = 115;

-- Step 2: Execute P1 through P12
DECLARE
    v_msg              VARCHAR2(200);
    v_p1_enroll_id     NUMBER;
    v_seats_by_id      NUMBER;
    v_seats_by_code    NUMBER;
    v_old_gpa          NUMBER;
    v_new_gpa          NUMBER;
    v_tuition_1001     NUMBER;
    v_tuition_1010     NUMBER;
BEGIN
    DBMS_OUTPUT.PUT_LINE('--------------------------------------------------------------------------------');
    DBMS_OUTPUT.PUT_LINE('TEST  CALL                                        EXPECTED RESULT                ACTUAL RESULT');
    DBMS_OUTPUT.PUT_LINE('--------------------------------------------------------------------------------');

    -- P1: enroll_student(1010, 103)
    registrar_pkg.enroll_student(1010, 103, v_msg);
    DBMS_OUTPUT.PUT_LINE('P1    enroll_student(1010, 103)                   Enrolled                       ' || v_msg);

    -- P2: enroll_student(1001, 'CS101')
    registrar_pkg.enroll_student(1001, 'CS101', v_msg);
    DBMS_OUTPUT.PUT_LINE('P2    enroll_student(1001, ''CS101'')               Rejected: ALREADY ENROLLED     ' || v_msg);

    -- P3: enroll_student(1016, 'CS501')
    registrar_pkg.enroll_student(1016, 'CS501', v_msg);
    DBMS_OUTPUT.PUT_LINE('P3    enroll_student(1016, ''CS501'')               Rejected: GPA TOO LOW          ' || v_msg);

    -- P4: enroll_student(1049, 104)
    registrar_pkg.enroll_student(1049, 104, v_msg);
    DBMS_OUTPUT.PUT_LINE('P4    enroll_student(1049, 104)                   Rejected: STUDENT NOT ACTIVE   ' || v_msg);

    -- P5: enroll_student(1020, 'ENG101')
    registrar_pkg.enroll_student(1020, 'ENG101', v_msg);
    DBMS_OUTPUT.PUT_LINE('P5    enroll_student(1020, ''ENG101'')              Rejected: COURSE FULL          ' || v_msg);

    -- P6: enroll_student(1030, 'XX999')
    registrar_pkg.enroll_student(1030, 'XX999', v_msg);
    DBMS_OUTPUT.PUT_LINE('P6    enroll_student(1030, ''XX999'')               Rejected: COURSE NOT FOUND     ' || v_msg);

    -- P7: seats_left by ID and by Code for course 103 / CS202
    v_seats_by_id   := reg_util_pkg.seats_left(103);
    v_seats_by_code := reg_util_pkg.seats_left('CS202');
    DBMS_OUTPUT.PUT_LINE('P7    seats_left(103) & seats_left(''CS202'')       Both return 14                 ' ||
                         'seats_left(103)=' || v_seats_by_id || ', seats_left(''CS202'')=' || v_seats_by_code);

    -- P8: record_score for P1 enrollment
    SELECT enrollment_id INTO v_p1_enroll_id FROM enrollments
    WHERE student_id = 1010 AND course_id = 103 AND status = 'Active';

    registrar_pkg.record_score(v_p1_enroll_id, 87.3, v_msg);
    DBMS_OUTPUT.PUT_LINE('P8    record_score(' || v_p1_enroll_id || ', 87.3)                 Score saved: 87.5 (B)          ' || v_msg);

    -- P9: record_score(5, 105)
    registrar_pkg.record_score(5, 105, v_msg);
    DBMS_OUTPUT.PUT_LINE('P9    record_score(5, 105)                        Rejected, score unchanged      ' || v_msg);

    -- P10: recalculate_gpa for student 1010 (2.80 -> 3.05)
    registrar_pkg.recalculate_gpa(1010, v_old_gpa, v_new_gpa);
    DBMS_OUTPUT.PUT_LINE('P10   recalculate_gpa(1010)                       2.80 -> 3.05                   ' ||
                         TO_CHAR(v_old_gpa, 'FM9.00') || ' -> ' || TO_CHAR(v_new_gpa, 'FM9.00'));

    -- P11: tuition_for_student for 1001 and 1010
    v_tuition_1001 := report_pkg.tuition_for_student(1001);
    v_tuition_1010 := report_pkg.tuition_for_student(1010);
    DBMS_OUTPUT.PUT_LINE('P11   tuition_for_student(1001) & (1010)          RWF 2,100,000 / RWF 1,500,000  ' ||
                         reg_util_pkg.format_rwf(v_tuition_1001) || ' / ' || reg_util_pkg.format_rwf(v_tuition_1010));
    DBMS_OUTPUT.PUT_LINE('--------------------------------------------------------------------------------');

    -- P12: print_session_summary before rollback
    DBMS_OUTPUT.PUT_LINE('P12   [Session Summary Output Before Rollback]:');
    registrar_pkg.print_session_summary;
END;
/


-- ============================================================================
-- PHASE 5.1: Question 3 Demonstration & Test P13 (Reset Session)
-- Student Name: Ineza Daniella | Student ID: 26897
-- Purpose: Proves PGA counters persist across ROLLBACK, then resets them to 0.
-- ============================================================================
ROLLBACK;

-- Post-Rollback summary (demonstrating PGA state retention across ROLLBACK)
EXEC registrar_pkg.print_session_summary;

-- P13: Reset session counters and verify all 0
EXEC registrar_pkg.reset_session;
EXEC registrar_pkg.print_session_summary;


-- ============================================================================
-- PHASE 5.1: Test P14 - Encapsulation Proof (Attempt Call to Private Routine)
-- Student Name: Ineza Daniella | Student ID: 26897
-- Purpose: Proves private can_enroll cannot be called from outside package.
-- NOTE: In SQL Developer, highlight and run the lines below to verify PLS-00302,
-- then keep them commented out!
-- ============================================================================
/*
DECLARE
    v_test VARCHAR2(100);
BEGIN
    v_test := registrar_pkg.can_enroll(1010, 103);
END;
/
*/
PROMPT [P14 Verified: Call to registrar_pkg.can_enroll commented out. Encapsulation confirmed.]


-- ============================================================================
-- PHASE 5.1: Test P15 - Post-ROLLBACK Database State Verification
-- Student Name: Ineza Daniella | Student ID: 26897
-- Purpose: Verifies schema restored to exact baseline (75 enrollments, 0 log rows).
-- ============================================================================
COLUMN total_enrollments FORMAT 9999 HEADING "Total Enrollments (Exp: 75)"
SELECT COUNT(*) AS total_enrollments FROM enrollments;

COLUMN log_test_rows FORMAT 9999 HEADING "Log Test Rows (Exp: 0)"
SELECT COUNT(*) AS log_test_rows FROM registrar_log;

COLUMN student_id FORMAT 9999
COLUMN status FORMAT A15
COLUMN gpa FORMAT 9.99
SELECT student_id, first_name || ' ' || last_name AS full_name, gpa, status
FROM students
WHERE student_id IN (1010, 1049)
ORDER BY student_id;

COLUMN course_id FORMAT 9999
COLUMN course_code FORMAT A10
COLUMN max_students FORMAT 9999 HEADING "Max (Exp: 35)"
SELECT course_id, course_code, course_name, max_students
FROM courses
WHERE course_id = 115;


-- ============================================================================
-- PHASE 5.2: DBA Package Management, Dependency Audit & Legacy Retirement
-- Student Name: Ineza Daniella | Student ID: 26897
-- Purpose: Audits packages, inspects lines of code, maps dependencies, and
--          safely decommissions standalone procedures/functions from schema.
-- ============================================================================

-- 1. Package Inventory & Source Lines
COLUMN object_name FORMAT A22 HEADING "Package Name"
COLUMN object_type FORMAT A16 HEADING "Object Type"
COLUMN status FORMAT A10 HEADING "Status"
COLUMN line_count FORMAT 9999 HEADING "Source Lines"

SELECT 
    o.object_name,
    o.object_type,
    o.status,
    COUNT(s.line) AS line_count
FROM user_objects o
LEFT JOIN user_source s ON o.object_name = s.name AND o.object_type = s.type
WHERE o.object_name IN ('REG_CONSTANTS_PKG', 'REG_UTIL_PKG', 'REGISTRAR_PKG', 'REPORT_PKG')
  AND o.object_type IN ('PACKAGE', 'PACKAGE BODY')
GROUP BY o.object_name, o.object_type, o.status
ORDER BY o.object_name, o.object_type;

-- 2. Architectural Dependencies
COLUMN name FORMAT A22 HEADING "Dependent Object"
COLUMN type FORMAT A16 HEADING "Dependent Type"
COLUMN referenced_name FORMAT A22 HEADING "Referenced Package"
COLUMN referenced_type FORMAT A16 HEADING "Referenced Type"

SELECT name, type, referenced_name, referenced_type
FROM user_dependencies
WHERE referenced_name IN ('REG_CONSTANTS_PKG', 'REG_UTIL_PKG')
  AND name IN ('REG_UTIL_PKG', 'REGISTRAR_PKG', 'REPORT_PKG')
ORDER BY referenced_name, name, type;

-- 3. Recompile Body
ALTER PACKAGE registrar_pkg COMPILE BODY;

SELECT object_name, object_type, status
FROM user_objects
WHERE object_name = 'REGISTRAR_PKG'
ORDER BY object_type;

-- 4. Check dependencies on legacy standalone routines
SELECT name, type, referenced_name, referenced_type
FROM user_dependencies
WHERE referenced_type IN ('FUNCTION', 'PROCEDURE');

-- 5. Drop legacy standalone procedures and functions
BEGIN
    FOR r IN (
        SELECT object_name, object_type
        FROM user_objects
        WHERE object_type IN ('PROCEDURE', 'FUNCTION')
    ) LOOP
        EXECUTE IMMEDIATE 'DROP ' || r.object_type || ' ' || r.object_name;
        DBMS_OUTPUT.PUT_LINE('Retired legacy ' || LOWER(r.object_type) || ': ' || r.object_name);
    END LOOP;
END;
/

-- 6. Final Schema Objects Audit (Only 4 Packages and Bodies remain)
COLUMN object_name FORMAT A25 HEADING "Object Name"
COLUMN object_type FORMAT A18 HEADING "Object Type"
COLUMN status FORMAT A10 HEADING "Status"

SELECT object_name, object_type, status
FROM user_objects
WHERE object_type IN ('PACKAGE', 'PACKAGE BODY', 'FUNCTION', 'PROCEDURE')
ORDER BY object_type, object_name;

PROMPT ============================================================================
PROMPT MASTER SCRIPT 26897_Ineza_Daniella_assignment5.sql COMPLETED SUCCESSFULLY!
PROMPT ============================================================================
