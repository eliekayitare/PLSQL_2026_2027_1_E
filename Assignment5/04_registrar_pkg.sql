
SET SERVEROUTPUT ON;

-- ===========================================
-- PACKAGE : registrar_pkg
-- Purpose : Manage enrollment, scores and GPA.
-- Public  : enroll_student (2 versions),
--           record_score, recalculate_gpa,
--           print_session_summary, reset_session.
-- Author  : Umwali Keza Kenia | ID: 29079
-- ===========================================

CREATE OR REPLACE PACKAGE registrar_pkg AS

    PROCEDURE enroll_student(
        p_student_id IN NUMBER,
        p_course_id IN NUMBER,
        p_message OUT VARCHAR2
    );

    PROCEDURE enroll_student(
        p_student_id IN NUMBER,
        p_course_code IN VARCHAR2,
        p_message OUT VARCHAR2
    );

    PROCEDURE record_score(
        p_enrollment_id IN NUMBER,
        p_score IN NUMBER,
        p_message OUT VARCHAR2
    );

    PROCEDURE recalculate_gpa(
        p_student_id IN NUMBER,
        p_old_gpa OUT NUMBER,
        p_new_gpa OUT NUMBER
    );

    PROCEDURE print_session_summary;

    PROCEDURE reset_session;

END registrar_pkg;
/

-- ===========================================
-- PACKAGE BODY : registrar_pkg
-- Purpose : Implement registrar operations.
-- Private : can_enroll, log_action, session
--           counters and initialization.
-- ===========================================

CREATE OR REPLACE PACKAGE BODY registrar_pkg AS

    -- Private session counters
    g_students_enrolled PLS_INTEGER := 0;
    g_enrollments_rejected PLS_INTEGER := 0;
    g_scores_saved PLS_INTEGER := 0;
    g_scores_rejected PLS_INTEGER := 0;
    g_gpas_updated PLS_INTEGER := 0;

    -- Private session information
    g_session_start TIMESTAMP;
    g_current_semester courses.semester%TYPE;


    -- =======================================
    -- PRIVATE FUNCTION: can_enroll
    -- Purpose: Check whether a student can
    --          enroll in a course.
    -- Parameters: Student ID and course ID.
    -- Returns: OK or the first failing rule.
    -- Rules: R1, R2, R3, R4.
    -- =======================================

    FUNCTION can_enroll(
        p_student_id IN NUMBER,
        p_course_id IN NUMBER
    ) RETURN VARCHAR2
    IS
        v_student_status students.status%TYPE;
        v_student_gpa students.gpa%TYPE;
        v_course_code courses.course_code%TYPE;
        v_course_level NUMBER;
        v_existing_count NUMBER;
    BEGIN
        -- Check whether the student exists.
        BEGIN
            SELECT status, gpa
            INTO v_student_status, v_student_gpa
            FROM students
            WHERE student_id = p_student_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RETURN 'STUDENT NOT FOUND';
        END;

        -- R1: Only active students can enroll.
        IF NVL(v_student_status, 'UNKNOWN')
           <> reg_constants_pkg.c_student_active THEN
            RETURN 'STUDENT NOT ACTIVE';
        END IF;

        -- Check whether the course exists.
        BEGIN
            SELECT course_code
            INTO v_course_code
            FROM courses
            WHERE course_id = p_course_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RETURN 'COURSE NOT FOUND';
        END;

        -- R2: Prevent duplicate enrollment.
        SELECT COUNT(*)
        INTO v_existing_count
        FROM enrollments
        WHERE student_id = p_student_id
          AND course_id = p_course_id;

        IF v_existing_count > 0 THEN
            RETURN 'ALREADY ENROLLED';
        END IF;

        -- R3: Check available seats.
        IF reg_util_pkg.seats_left(p_course_id) <= 0 THEN
            RETURN 'COURSE FULL';
        END IF;

        -- R4: Students need GPA 3.0 for 500-level courses.
        v_course_level :=
            TO_NUMBER(REGEXP_SUBSTR(v_course_code, '[0-9]+'));

        IF v_course_level >= 500
           AND NVL(v_student_gpa, 0)
               < reg_constants_pkg.c_min_gpa_500 THEN
            RETURN 'GPA TOO LOW';
        END IF;

        RETURN 'OK';
    END can_enroll;


    -- =======================================
    -- PRIVATE PROCEDURE: log_action
    -- Purpose: Record registrar actions.
    -- Parameters: Action, student, course,
    --              and action details.
    -- Rules: R8, R9.
    -- =======================================

    PROCEDURE log_action(
        p_action IN VARCHAR2,
        p_student_id IN NUMBER,
        p_course_id IN NUMBER,
        p_details IN VARCHAR2
    )
    IS
    BEGIN
        INSERT INTO registrar_log (
            log_id,
            action,
            student_id,
            course_id,
            details,
            logged_by,
            logged_at
        )
        VALUES (
            registrar_log_seq.NEXTVAL,
            p_action,
            p_student_id,
            p_course_id,
            p_details,
            USER,
            SYSDATE
        );
    END log_action;


    -- =======================================
    -- PUBLIC PROCEDURE: enroll_student
    -- Purpose: Enroll a student using course ID.
    -- Parameters: Student ID, course ID,
    --              and output message.
    -- Rules: R1, R2, R3, R4, R8, R9.
    -- =======================================

    PROCEDURE enroll_student(
        p_student_id IN NUMBER,
        p_course_id IN NUMBER,
        p_message OUT VARCHAR2
    )
    IS
        v_result VARCHAR2(50);
        v_student_name VARCHAR2(200);
        v_course_code courses.course_code%TYPE;
    BEGIN
        -- Validate the enrollment.
        v_result := can_enroll(p_student_id, p_course_id);

        IF v_result <> 'OK' THEN
            g_enrollments_rejected :=
                g_enrollments_rejected + 1;

            p_message := 'Rejected: ' || v_result;

            log_action(
                reg_constants_pkg.c_log_enroll_rejected,
                p_student_id,
                p_course_id,
                p_message
            );

            DBMS_OUTPUT.PUT_LINE(p_message);
            RETURN;
        END IF;

        -- Get student name and course code.
        v_student_name :=
            reg_util_pkg.student_name(p_student_id);

        SELECT course_code
        INTO v_course_code
        FROM courses
        WHERE course_id = p_course_id;

        -- Create the enrollment.
        INSERT INTO enrollments (
            enrollment_id,
            student_id,
            course_id,
            enrollment_date,
            grade,
            score,
            status
        )
        VALUES (
            enrollment_seq.NEXTVAL,
            p_student_id,
            p_course_id,
            SYSDATE,
            NULL,
            NULL,
            reg_constants_pkg.c_enrollment_active
        );

        g_students_enrolled := g_students_enrolled + 1;

        p_message :=
            'Enrolled: ' || v_student_name ||
            ' in ' || v_course_code ||
            ' (' || NVL(g_current_semester, 'Unknown semester') || ')';

        log_action(
            reg_constants_pkg.c_log_enroll,
            p_student_id,
            p_course_id,
            p_message
        );

        DBMS_OUTPUT.PUT_LINE(p_message);
    END enroll_student;


    -- =======================================
    -- PUBLIC PROCEDURE: enroll_student
    -- Purpose: Enroll a student using course code.
    -- Parameters: Student ID, course code,
    --              and output message.
    -- Rules: R1, R2, R3, R4, R8, R9.
    -- =======================================

    PROCEDURE enroll_student(
        p_student_id IN NUMBER,
        p_course_code IN VARCHAR2,
        p_message OUT VARCHAR2
    )
    IS
        v_course_id courses.course_id%TYPE;
    BEGIN
        -- Find the course ID using its course code.
        BEGIN
            SELECT course_id
            INTO v_course_id
            FROM courses
            WHERE course_code = p_course_code;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                v_course_id := NULL;
        END;

        -- Call the ID version so enrollment logic
        -- is implemented in only one place.
        enroll_student(
            p_student_id,
            v_course_id,
            p_message
        );
    END enroll_student;


    -- =======================================
    -- PUBLIC PROCEDURE: record_score
    -- Purpose: Validate and save an enrollment score.
    -- Parameters: Enrollment ID, score,
    --              and output message.
    -- Rules: R5, R6, R8, R9.
    -- =======================================

    PROCEDURE record_score(
        p_enrollment_id IN NUMBER,
        p_score IN NUMBER,
        p_message OUT VARCHAR2
    )
    IS
        v_student_id enrollments.student_id%TYPE;
        v_course_id enrollments.course_id%TYPE;
        v_rounded_score NUMBER;
        v_grade VARCHAR2(2);
    BEGIN
        -- Find the enrollment.
        BEGIN
            SELECT student_id, course_id
            INTO v_student_id, v_course_id
            FROM enrollments
            WHERE enrollment_id = p_enrollment_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                g_scores_rejected := g_scores_rejected + 1;

                p_message := 'Rejected: ENROLLMENT NOT FOUND';

                log_action(
                    reg_constants_pkg.c_log_score_rejected,
                    NULL,
                    NULL,
                    p_message
                );

                DBMS_OUTPUT.PUT_LINE(p_message);
                RETURN;
        END;

        -- R5: Validate the score range.
        IF p_score IS NULL
           OR p_score < reg_constants_pkg.c_min_score
           OR p_score > reg_constants_pkg.c_max_score THEN

            g_scores_rejected := g_scores_rejected + 1;

            p_message := 'Rejected: INVALID SCORE';

            log_action(
                reg_constants_pkg.c_log_score_rejected,
                v_student_id,
                v_course_id,
                p_message
            );

            DBMS_OUTPUT.PUT_LINE(p_message);
            RETURN;
        END IF;

        -- Round the score and determine its grade.
        v_rounded_score := reg_util_pkg.round_score(p_score);
        v_grade := reg_util_pkg.letter_grade(v_rounded_score);

        -- Save the score and grade.
        UPDATE enrollments
        SET score = v_rounded_score,
            grade = v_grade
        WHERE enrollment_id = p_enrollment_id;

        g_scores_saved := g_scores_saved + 1;

        p_message :=
            'Score saved: ' || TO_CHAR(v_rounded_score) ||
            ' (' || v_grade || ')';

        log_action(
            reg_constants_pkg.c_log_score,
            v_student_id,
            v_course_id,
            p_message
        );

        DBMS_OUTPUT.PUT_LINE(p_message);
    END record_score;


    -- =======================================
    -- PUBLIC PROCEDURE: recalculate_gpa
    -- Purpose: Recalculate a student's GPA.
    -- Parameters: Student ID, old GPA and new GPA.
    -- Rules: R7, R8, R9.
    -- =======================================

    PROCEDURE recalculate_gpa(
        p_student_id IN NUMBER,
        p_old_gpa OUT NUMBER,
        p_new_gpa OUT NUMBER
    )
    IS
        v_average_score NUMBER;
        v_graded_count NUMBER;
    BEGIN
        -- Read the student's current GPA.
        BEGIN
            SELECT gpa
            INTO p_old_gpa
            FROM students
            WHERE student_id = p_student_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                p_old_gpa := NULL;
                p_new_gpa := NULL;

                DBMS_OUTPUT.PUT_LINE('Student not found');
                RETURN;
        END;

        -- Calculate the average of graded enrollments.
        SELECT AVG(score), COUNT(score)
        INTO v_average_score, v_graded_count
        FROM enrollments
        WHERE student_id = p_student_id;

        -- R7: Do not change GPA when no scores exist.
        IF v_graded_count = 0 THEN
            p_new_gpa := p_old_gpa;

            DBMS_OUTPUT.PUT_LINE(
                'No graded courses. GPA unchanged.'
            );

            RETURN;
        END IF;

        -- Calculate GPA using the configured divisor.
        p_new_gpa :=
            LEAST(
                ROUND(
                    v_average_score /
                    reg_constants_pkg.c_gpa_divisor,
                    2
                ),
                reg_constants_pkg.c_max_gpa
            );

        -- Update only when the GPA has changed.
        IF NVL(p_old_gpa, -1) <> NVL(p_new_gpa, -1) THEN

            UPDATE students
            SET gpa = p_new_gpa
            WHERE student_id = p_student_id;

            g_gpas_updated := g_gpas_updated + 1;

            log_action(
                reg_constants_pkg.c_log_gpa_update,
                p_student_id,
                NULL,
                'GPA changed from ' ||
                NVL(TO_CHAR(p_old_gpa), 'NULL') ||
                ' to ' || TO_CHAR(p_new_gpa)
            );

            DBMS_OUTPUT.PUT_LINE(
                'GPA updated from ' ||
                NVL(TO_CHAR(p_old_gpa), 'NULL') ||
                ' to ' || TO_CHAR(p_new_gpa)
            );
        ELSE
            DBMS_OUTPUT.PUT_LINE('GPA unchanged');
        END IF;
    END recalculate_gpa;


    -- =======================================
    -- PUBLIC PROCEDURE: print_session_summary
    -- Purpose: Display current session counters.
    -- Parameters: None.
    -- =======================================

    PROCEDURE print_session_summary
    IS
    BEGIN
        DBMS_OUTPUT.PUT_LINE('================================');
        DBMS_OUTPUT.PUT_LINE('REGISTRAR SESSION SUMMARY');
        DBMS_OUTPUT.PUT_LINE('Session started: ' ||
            TO_CHAR(g_session_start, 'YYYY-MM-DD HH24:MI:SS'));

        DBMS_OUTPUT.PUT_LINE(
            'Students enrolled: ' || g_students_enrolled
        );

        DBMS_OUTPUT.PUT_LINE(
            'Enrollments rejected: ' || g_enrollments_rejected
        );

        DBMS_OUTPUT.PUT_LINE(
            'Scores saved: ' || g_scores_saved
        );

        DBMS_OUTPUT.PUT_LINE(
            'Scores rejected: ' || g_scores_rejected
        );

        DBMS_OUTPUT.PUT_LINE(
            'GPAs updated: ' || g_gpas_updated
        );

        DBMS_OUTPUT.PUT_LINE('================================');
    END print_session_summary;


    -- =======================================
    -- PUBLIC PROCEDURE: reset_session
    -- Purpose: Reset all session counters.
    -- Parameters: None.
    -- =======================================

    PROCEDURE reset_session
    IS
    BEGIN
        g_students_enrolled := 0;
        g_enrollments_rejected := 0;
        g_scores_saved := 0;
        g_scores_rejected := 0;
        g_gpas_updated := 0;

        DBMS_OUTPUT.PUT_LINE('Registrar session counters reset');
    END reset_session;


-- ===========================================
-- PACKAGE INITIALIZATION
-- Purpose: Record session start time, read the
--          current semester and display a message.
-- ===========================================

BEGIN
    g_session_start := SYSTIMESTAMP;

    SELECT MAX(semester)
    INTO g_current_semester
    FROM courses;

    DBMS_OUTPUT.PUT_LINE(
        'registrar_pkg loaded for ' ||
        NVL(g_current_semester, 'Unknown semester')
    );

END registrar_pkg;
/

SET SERVEROUTPUT ON;

-- PHASE 3 - TEST 1: ENROLLMENT PROCEDURES

-- Test 1A: Successful enrollment using COURSE_ID
SAVEPOINT test_1a;

DECLARE
    v_message VARCHAR2(300);
BEGIN
    registrar_pkg.enroll_student(
        p_student_id => 1010,
        p_course_id  => 103,
        p_message    => v_message
    );

    DBMS_OUTPUT.PUT_LINE('TEST 1A - COURSE_ID: ' || v_message);
END;
/

ROLLBACK TO test_1a;


-- Test 1B: Successful enrollment using COURSE_CODE
SAVEPOINT test_1b;

DECLARE
    v_message VARCHAR2(300);
BEGIN
    registrar_pkg.enroll_student(
        p_student_id  => 1049,
        p_course_code => 'CS202',
        p_message     => v_message
    );

    DBMS_OUTPUT.PUT_LINE('TEST 1B - COURSE_CODE: ' || v_message);
END;
/

ROLLBACK TO test_1b;


-- Test 1C: Duplicate enrollment
SAVEPOINT test_1c;

DECLARE
    v_message VARCHAR2(300);
BEGIN
    registrar_pkg.enroll_student(
        p_student_id => 1001,
        p_course_id  => 101,
        p_message    => v_message
    );

    DBMS_OUTPUT.PUT_LINE('TEST 1C - DUPLICATE: ' || v_message);
END;
/

ROLLBACK TO test_1c;


-- Test 1D: Student not found
SAVEPOINT test_1d;

DECLARE
    v_message VARCHAR2(300);
BEGIN
    registrar_pkg.enroll_student(
        p_student_id => 99999,
        p_course_id  => 103,
        p_message    => v_message
    );

    DBMS_OUTPUT.PUT_LINE('TEST 1D - MISSING STUDENT: ' || v_message);
END;
/

ROLLBACK TO test_1d;


-- Test 1E: Student not active
SAVEPOINT test_1e;

UPDATE students
SET status = 'Suspended'
WHERE student_id = 1049;

DECLARE
    v_message VARCHAR2(300);
BEGIN
    registrar_pkg.enroll_student(
        p_student_id => 1049,
        p_course_id  => 103,
        p_message    => v_message
    );

    DBMS_OUTPUT.PUT_LINE('TEST 1E - INACTIVE STUDENT: ' || v_message);
END;
/

ROLLBACK TO test_1e;


-- Test 1F: Course not found
SAVEPOINT test_1f;

DECLARE
    v_message VARCHAR2(300);
BEGIN
    registrar_pkg.enroll_student(
        p_student_id  => 1010,
        p_course_code => 'XX999',
        p_message     => v_message
    );

    DBMS_OUTPUT.PUT_LINE('TEST 1F - MISSING COURSE: ' || v_message);
END;
/

ROLLBACK TO test_1f;


-- Test 1G: Course full
SAVEPOINT test_1g;

UPDATE courses
SET max_students = (
    SELECT COUNT(*)
    FROM enrollments
    WHERE course_id = 103
      AND status = 'Active'
)
WHERE course_id = 103;

DECLARE
    v_message VARCHAR2(300);
BEGIN
    registrar_pkg.enroll_student(
        p_student_id => 1010,
        p_course_id  => 103,
        p_message    => v_message
    );

    DBMS_OUTPUT.PUT_LINE('TEST 1G - COURSE FULL: ' || v_message);
END;
/

ROLLBACK TO test_1g;


-- Test 1H: GPA too low for 500-level course
SAVEPOINT test_1h;

DECLARE
    v_message VARCHAR2(300);
BEGIN
    registrar_pkg.enroll_student(
        p_student_id => 1016,
        p_course_id  => 110,
        p_message    => v_message
    );

    DBMS_OUTPUT.PUT_LINE('TEST 1H - GPA CHECK: ' || v_message);
END;
/

ROLLBACK TO test_1h;


-- Display session counters
BEGIN
    DBMS_OUTPUT.PUT_LINE('SESSION SUMMARY AFTER ENROLLMENT TESTS:');
    registrar_pkg.print_session_summary;
END;
/


SET SERVEROUTPUT ON;

-- PHASE 3 - TEST 2: SCORE RECORDING

-- 2A: Valid score and rounding
SAVEPOINT test_2a;

DECLARE
    v_message VARCHAR2(300);
BEGIN
    registrar_pkg.record_score(
        p_enrollment_id => 1,
        p_score         => 87.3,
        p_message       => v_message
    );

    DBMS_OUTPUT.PUT_LINE('TEST 2A - VALID SCORE: ' || v_message);
END;
/

ROLLBACK TO test_2a;


-- 2B: Invalid score above 100
SAVEPOINT test_2b;

DECLARE
    v_message VARCHAR2(300);
BEGIN
    registrar_pkg.record_score(
        p_enrollment_id => 1,
        p_score         => 105,
        p_message       => v_message
    );

    DBMS_OUTPUT.PUT_LINE('TEST 2B - INVALID SCORE: ' || v_message);
END;
/

ROLLBACK TO test_2b;


-- 2C: Enrollment not found
SAVEPOINT test_2c;

DECLARE
    v_message VARCHAR2(300);
BEGIN
    registrar_pkg.record_score(
        p_enrollment_id => 999999,
        p_score         => 85,
        p_message       => v_message
    );

    DBMS_OUTPUT.PUT_LINE('TEST 2C - MISSING ENROLLMENT: ' || v_message);
END;
/

ROLLBACK TO test_2c;


-- Display session summary
BEGIN
    DBMS_OUTPUT.PUT_LINE('SESSION SUMMARY AFTER TEST 2');
    registrar_pkg.print_session_summary;
END;
/



SET SERVEROUTPUT ON;

-- PHASE 3 - TEST 3: GPA RECALCULATION

-- 3A: Recalculate GPA after temporarily changing a score
SAVEPOINT test_3a;

DECLARE
    v_message VARCHAR2(300);
    v_old_gpa NUMBER;
    v_new_gpa NUMBER;
BEGIN
    registrar_pkg.record_score(
        p_enrollment_id => 1,
        p_score         => 50,
        p_message       => v_message
    );

    DBMS_OUTPUT.PUT_LINE('TEMPORARY SCORE UPDATE: ' || v_message);

    registrar_pkg.recalculate_gpa(
        p_student_id => 1001,
        p_old_gpa    => v_old_gpa,
        p_new_gpa    => v_new_gpa
    );

    DBMS_OUTPUT.PUT_LINE('OLD GPA: ' || v_old_gpa);
    DBMS_OUTPUT.PUT_LINE('NEW GPA: ' || v_new_gpa);
END;
/

ROLLBACK TO test_3a;


-- 3B: Student with no graded courses
SAVEPOINT test_3b;

DECLARE
    v_student_id students.student_id%TYPE;
    v_old_gpa NUMBER;
    v_new_gpa NUMBER;
BEGIN
    SELECT MIN(student_id)
    INTO v_student_id
    FROM (
        SELECT s.student_id
        FROM students s
        LEFT JOIN enrollments e
            ON e.student_id = s.student_id
        GROUP BY s.student_id
        HAVING COUNT(e.score) = 0
    );

    IF v_student_id IS NOT NULL THEN

        DBMS_OUTPUT.PUT_LINE(
            'TEST STUDENT ID: ' || v_student_id
        );

        registrar_pkg.recalculate_gpa(
            p_student_id => v_student_id,
            p_old_gpa    => v_old_gpa,
            p_new_gpa    => v_new_gpa
        );

        DBMS_OUTPUT.PUT_LINE('OLD GPA: ' || v_old_gpa);
        DBMS_OUTPUT.PUT_LINE('NEW GPA: ' || v_new_gpa);

    ELSE
        DBMS_OUTPUT.PUT_LINE(
            'No student without graded courses was found.'
        );
    END IF;
END;
/

ROLLBACK TO test_3b;


-- Display session summary
BEGIN
    DBMS_OUTPUT.PUT_LINE('SESSION SUMMARY AFTER TEST 3');
    registrar_pkg.print_session_summary;
END;
/



SET SERVEROUTPUT ON;

-- PHASE 3 - TEST 4: SESSION MANAGEMENT

-- 4A: Display current session summary
BEGIN
    DBMS_OUTPUT.PUT_LINE('TEST 4A - CURRENT SESSION SUMMARY');
    registrar_pkg.print_session_summary;
END;
/

-- 4B: Reset session counters
BEGIN
    registrar_pkg.reset_session;
    DBMS_OUTPUT.PUT_LINE('TEST 4B - SESSION RESET COMPLETED');
END;
/

-- 4C: Confirm all counters are zero
BEGIN
    DBMS_OUTPUT.PUT_LINE('TEST 4C - SUMMARY AFTER RESET');
    registrar_pkg.print_session_summary;
END;
/

