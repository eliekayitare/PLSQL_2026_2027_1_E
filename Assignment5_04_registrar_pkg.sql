-- ============================================================================
-- PACKAGE : registrar_pkg
-- Purpose : Core registrar operations including student enrollment (by ID or
--           course code), score recording, GPA recalculation, and session-level
--           activity tracking (Rules R1-R9).
-- Public  : enroll_student (2 overloads), record_score, recalculate_gpa,
--           print_session_summary, reset_session
-- Author  : [Your Name] | ID: [Your ID]
-- ============================================================================

CREATE OR REPLACE PACKAGE registrar_pkg AS

    -- Overload 1: Enroll a student using numeric course_id
    PROCEDURE enroll_student(
        p_student_id IN  NUMBER,
        p_course_id  IN  NUMBER,
        p_message    OUT VARCHAR2
    );

    -- Overload 2: Enroll a student using text course_code (e.g. 'CS202')
    PROCEDURE enroll_student(
        p_student_id  IN  NUMBER,
        p_course_code IN  VARCHAR2,
        p_message     OUT VARCHAR2
    );

    -- Validate, round, and save a score; update letter grade and student GPA
    PROCEDURE record_score(
        p_enrollment_id IN  NUMBER,
        p_score         IN  NUMBER,
        p_message       OUT VARCHAR2
    );

    -- Recalculate student's GPA from graded courses (Rule R7)
    PROCEDURE recalculate_gpa(
        p_student_id IN  NUMBER,
        p_old_gpa    OUT NUMBER,
        p_new_gpa    OUT NUMBER
    );

    -- Print current session counters and session start timestamp
    PROCEDURE print_session_summary;

    -- Reset all session counters back to zero
    PROCEDURE reset_session;

END registrar_pkg;
/

CREATE OR REPLACE PACKAGE BODY registrar_pkg AS

    -- ========================================================================
    -- Private Session State Variables
    -- ========================================================================
    g_session_start     TIMESTAMP;
    g_current_semester  courses.semester%TYPE;

    g_enrolled_count    NUMBER := 0;
    g_rejected_count    NUMBER := 0;
    g_scores_saved      NUMBER := 0;
    g_scores_rejected   NUMBER := 0;
    g_gpa_updates       NUMBER := 0;

    -- ========================================================================
    -- Private Procedure : log_action
    -- Purpose           : Inserts one audit record into REGISTRAR_LOG (Rule R8).
    --                     Does NOT commit or rollback (Rule R9).
    -- ========================================================================
    PROCEDURE log_action(
        p_action     IN VARCHAR2,
        p_student_id IN NUMBER,
        p_course_id  IN NUMBER,
        p_message    IN VARCHAR2
    ) IS
    BEGIN
        INSERT INTO registrar_log (
            log_id,
            timestamp,
            action,
            student_id,
            course_id,
            message
        ) VALUES (
            registrar_log_seq.NEXTVAL,
            SYSTIMESTAMP,
            p_action,
            p_student_id,
            TO_CHAR(p_course_id),
            NVL(p_message, 'No details')
        );
    END log_action;

    -- ========================================================================
    -- Private Function : can_enroll
    -- Purpose          : Checks enrollment eligibility rules R1-R4 in strict
    --                    priority order.
    -- Returns          : 'OK' or the first failing rule message.
    -- ========================================================================
    FUNCTION can_enroll(
        p_student_id IN NUMBER,
        p_course_id  IN NUMBER
    ) RETURN VARCHAR2 IS
        v_student_status students.status%TYPE;
        v_student_gpa    students.gpa%TYPE;
        v_course_code    courses.course_code%TYPE;
        v_dup_count      NUMBER;
        v_seats          NUMBER;
    BEGIN
        -- 1. Check STUDENT NOT FOUND & STUDENT NOT ACTIVE (Rule R1)
        BEGIN
            SELECT status, NVL(gpa, 0)
              INTO v_student_status, v_student_gpa
              FROM students
             WHERE student_id = p_student_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RETURN 'STUDENT NOT FOUND';
        END;

        IF v_student_status <> reg_constants_pkg.c_status_active THEN
            RETURN 'STUDENT NOT ACTIVE';
        END IF;

        -- 2. Check COURSE NOT FOUND
        BEGIN
            SELECT course_code
              INTO v_course_code
              FROM courses
             WHERE course_id = p_course_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RETURN 'COURSE NOT FOUND';
        END;

        -- 3. Check ALREADY ENROLLED (Rule R2)
        SELECT COUNT(*)
          INTO v_dup_count
          FROM enrollments
         WHERE student_id = p_student_id
           AND course_id  = p_course_id
           AND status     = reg_constants_pkg.c_status_active;

        IF v_dup_count > 0 THEN
            RETURN 'ALREADY ENROLLED';
        END IF;

        -- 4. Check COURSE FULL using reg_util_pkg.seats_left (Rule R3)
        v_seats := reg_util_pkg.seats_left(p_course_id);
        IF v_seats IS NULL OR v_seats <= 0 THEN
            RETURN 'COURSE FULL';
        END IF;

        -- 5. Check 500-level GPA requirement (Rule R4)
        IF REGEXP_LIKE(v_course_code, '^[A-Za-z]+' || reg_constants_pkg.c_upper_level_code)
           AND v_student_gpa < reg_constants_pkg.c_min_gpa_500_level THEN
            RETURN 'GPA TOO LOW';
        END IF;

        RETURN 'OK';
    END can_enroll;

    -- ========================================================================
    -- Procedure : enroll_student (Overload 1 - by course_id)
    -- Purpose   : Enrolls a student in a course after checking can_enroll.
    -- Params    : p_student_id IN, p_course_id IN, p_message OUT
    -- Rules     : R1, R2, R3, R4, R8, R9
    -- ========================================================================
    PROCEDURE enroll_student(
        p_student_id IN  NUMBER,
        p_course_id  IN  NUMBER,
        p_message    OUT VARCHAR2
    ) IS
        v_check         VARCHAR2(100);
        v_course_code   courses.course_code%TYPE;
        v_semester      courses.semester%TYPE;
        v_new_enroll_id enrollments.enrollment_id%TYPE;
    BEGIN
        v_check := can_enroll(p_student_id, p_course_id);

        IF v_check <> 'OK' THEN
            p_message := 'Rejected: ' || v_check;
            g_rejected_count := g_rejected_count + 1;
            log_action(
                p_action     => reg_constants_pkg.c_log_enroll_rejected,
                p_student_id => p_student_id,
                p_course_id  => p_course_id,
                p_message    => p_message
            );
            RETURN;
        END IF;

        -- Retrieve course_code and semester for the confirmation message
        SELECT course_code, NVL(semester, g_current_semester)
          INTO v_course_code, v_semester
          FROM courses
         WHERE course_id = p_course_id;

        -- Generate next enrollment_id safely
        SELECT NVL(MAX(enrollment_id), 0) + 1
          INTO v_new_enroll_id
          FROM enrollments;

        INSERT INTO enrollments (
            enrollment_id,
            student_id,
            course_id,
            enrollment_date,
            status
        ) VALUES (
            v_new_enroll_id,
            p_student_id,
            p_course_id,
            SYSDATE,
            reg_constants_pkg.c_status_active
        );

        p_message := 'Enrolled: ' || reg_util_pkg.student_name(p_student_id)
                     || ' in ' || v_course_code
                     || ' (' || v_semester || ')';

        g_enrolled_count := g_enrolled_count + 1;

        log_action(
            p_action     => reg_constants_pkg.c_log_enroll,
            p_student_id => p_student_id,
            p_course_id  => p_course_id,
            p_message    => p_message
        );
    END enroll_student;

    -- ========================================================================
    -- Procedure : enroll_student (Overload 2 - by course_code)
    -- Purpose   : Looks up course_id from course_code and delegates to Overload 1.
    -- Params    : p_student_id IN, p_course_code IN, p_message OUT
    -- Rules     : R1-R4, R8, R9
    -- ========================================================================
    PROCEDURE enroll_student(
        p_student_id  IN  NUMBER,
        p_course_code IN  VARCHAR2,
        p_message     OUT VARCHAR2
    ) IS
        v_course_id courses.course_id%TYPE;
    BEGIN
        SELECT course_id
          INTO v_course_id
          FROM courses
         WHERE UPPER(TRIM(course_code)) = UPPER(TRIM(p_course_code));

        -- Delegate to the course_id version so enrollment logic exists only once
        enroll_student(
            p_student_id => p_student_id,
            p_course_id  => v_course_id,
            p_message    => p_message
        );
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            p_message := 'Rejected: COURSE NOT FOUND';
            g_rejected_count := g_rejected_count + 1;
            log_action(
                p_action     => reg_constants_pkg.c_log_enroll_rejected,
                p_student_id => p_student_id,
                p_course_id  => NULL,
                p_message    => p_message || ' (' || p_course_code || ')'
            );
    END enroll_student;

    -- ========================================================================
    -- Procedure : record_score
    -- Purpose   : Validates score range [0..100], rounds to nearest 0.5, saves
    --             score and letter grade, and logs the score action.
    -- Params    : p_enrollment_id IN, p_score IN, p_message OUT
    -- Rules     : R5, R6, R8, R9
    -- ========================================================================
    PROCEDURE record_score(
        p_enrollment_id IN  NUMBER,
        p_score         IN  NUMBER,
        p_message       OUT VARCHAR2
    ) IS

v_student_id enrollments.student_id%TYPE;
v_course_id  enrollments.course_id%TYPE;
v_rounded    NUMBER;
v_grade      VARCHAR2(2);
BEGIN
-- Verify enrollment exists
BEGIN
SELECT student_id, course_id
INTO v_student_id, v_course_id
FROM enrollments
WHERE enrollment_id = p_enrollment_id;
EXCEPTION
WHEN NO_DATA_FOUND THEN
p_message := 'Rejected: ENROLLMENT NOT FOUND';
g_scores_rejected := g_scores_rejected + 1;
log_action(
p_action     => reg_constants_pkg.c_log_score_rejected,
p_student_id => NULL,
p_course_id  => NULL,
p_message    => p_message || ' (ID ' || p_enrollment_id || ')'
);
RETURN;
END;
-- Validate score bounds (Rule R5)
IF p_score IS NULL
OR p_score < reg_constants_pkg.c_min_score
OR p_score > reg_constants_pkg.c_max_score THEN
p_message := 'Rejected: SCORE OUT OF RANGE';
g_scores_rejected := g_scores_rejected + 1;
log_action(
p_action     => reg_constants_pkg.c_log_score_rejected,
p_student_id => v_student_id,
p_course_id  => v_course_id,
p_message    => p_message || ' (' || NVL(TO_CHAR(p_score), 'NULL') || ')'
);
RETURN;
END IF;
-- Round score and compute letter grade (Rules R5 & R6)
v_rounded := reg_util_pkg.round_score(p_score);
v_grade   := reg_util_pkg.letter_grade(v_rounded);
UPDATE enrollments
SET score = v_rounded,
grade = v_grade
WHERE enrollment_id = p_enrollment_id;
p_message := 'Score saved: ' || TO_CHAR(v_rounded, 'FM990.0') || ' (' || v_grade || ')';
g_scores_saved := g_scores_saved + 1;
log_action(
p_action     => reg_constants_pkg.c_log_score,
p_student_id => v_student_id,
p_course_id  => v_course_id,
p_message    => p_message
);
END record_score;
-- ========================================================================
-- Procedure : recalculate_gpa
-- Purpose   : Computes average of graded scores / 25, rounded to 2 decimals
--             and capped at 4.00, only if at least one course is graded.
-- Params    : p_student_id IN, p_old_gpa OUT, p_new_gpa OUT
-- Rules     : R7, R8, R9
-- ========================================================================
PROCEDURE recalculate_gpa(
p_student_id IN  NUMBER,
p_old_gpa    OUT NUMBER,
p_new_gpa    OUT NUMBER
) IS
v_graded_count NUMBER;
v_avg_score    NUMBER;
v_calc_gpa     NUMBER;
BEGIN
SELECT gpa
INTO p_old_gpa
FROM students
WHERE student_id = p_student_id;
SELECT COUNT(score), AVG(score)
INTO v_graded_count, v_avg_score
FROM enrollments
WHERE student_id = p_student_id
AND score IS NOT NULL;
-- Rule R7: recalculated only when at least one course is graded
IF v_graded_count = 0 THEN
p_new_gpa := p_old_gpa;
RETURN;
END IF;
v_calc_gpa := LEAST(
ROUND(v_avg_score / reg_constants_pkg.c_gpa_divisor, 2),
reg_constants_pkg.c_max_gpa
);
p_new_gpa := v_calc_gpa;
UPDATE students
SET gpa = p_new_gpa
WHERE student_id = p_student_id;
g_gpa_updates := g_gpa_updates + 1;
log_action(
p_action     => reg_constants_pkg.c_log_gpa_update,
p_student_id => p_student_id,
p_course_id  => NULL,
p_message    => 'GPA updated: ' || NVL(TO_CHAR(p_old_gpa, 'FM0.00'), 'NULL')
|| ' -> ' || TO_CHAR(p_new_gpa, 'FM0.00')
);
EXCEPTION
WHEN NO_DATA_FOUND THEN
p_old_gpa := NULL;
p_new_gpa := NULL;
END recalculate_gpa;
-- ========================================================================
-- Procedure : print_session_summary
-- Purpose   : Displays session start time and all session activity counters.
-- ========================================================================
PROCEDURE print_session_summary IS
BEGIN
DBMS_OUTPUT.PUT_LINE('==========================================');
DBMS_OUTPUT.PUT_LINE('SESSION SUMMARY');
DBMS_OUTPUT.PUT_LINE('Session started : ' || TO_CHAR(g_session_start, 'YYYY-MM-DD HH24:MI:SS'));
DBMS_OUTPUT.PUT_LINE('Enrolled        : ' || g_enrolled_count);
DBMS_OUTPUT.PUT_LINE('Rejected        : ' || g_rejected_count);
DBMS_OUTPUT.PUT_LINE('Scores saved    : ' || g_scores_saved);
DBMS_OUTPUT.PUT_LINE('Scores rejected : ' || g_scores_rejected);
DBMS_OUTPUT.PUT_LINE('GPA updates     : ' || g_gpa_updates);
DBMS_OUTPUT.PUT_LINE('==========================================');
END print_session_summary;
-- ========================================================================
-- Procedure : reset_session
-- Purpose   : Resets all session activity counters back to zero.
-- ========================================================================
PROCEDURE reset_session IS
BEGIN
g_enrolled_count  := 0;
g_rejected_count  := 0;
g_scores_saved    := 0;
g_scores_rejected := 0;
g_gpa_updates     := 0;
END reset_session;
-- ============================================================================
-- Initialization Section (runs once per database session on first reference)
-- ============================================================================
BEGIN
g_session_start := SYSTIMESTAMP;
BEGIN
SELECT MAX(semester)
INTO g_current_semester
FROM courses;
EXCEPTION
WHEN NO_DATA_FOUND THEN
g_current_semester := 'Unknown Semester';
END;
DBMS_OUTPUT.PUT_LINE('registrar_pkg loaded for ' || g_current_semester);
END registrar_pkg;
/
SHOW ERRORS PACKAGE registrar_pkg;
SHOW ERRORS PACKAGE BODY registrar_pkg;