
-- ===========================================
-- PACKAGE: registrar_pkg
-- Purpose: Enrollment, scores, GPA and session
--          management (R1-R9)
-- Public : enroll_student (2 versions),
--          record_score, recalculate_gpa,
--          print_session_summary, reset_session
-- Author : Isaro Rubagumya Roxane | ID: 28762
-- ===========================================

SET SERVEROUTPUT ON;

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
-- PACKAGE BODY: registrar_pkg
-- Purpose: Implements registrar operations.
-- Private: can_enroll, log_action, session
--          counters and initialization values.
-- ===========================================

CREATE OR REPLACE PACKAGE BODY registrar_pkg AS

    -- Private session counters
    v_students_enrolled NUMBER := 0;
    v_enrollments_rejected NUMBER := 0;
    v_scores_saved NUMBER := 0;
    v_scores_rejected NUMBER := 0;
    v_gpas_updated NUMBER := 0;

    -- Private session information
    v_session_start TIMESTAMP;
    v_current_semester VARCHAR2(30);


    -- ---------------------------------------
    -- Function: can_enroll
    -- Purpose : Checks whether a student can
    --           enroll in a course.
    -- Parameters: student ID and course ID.
    -- Returns : OK or first failing rule.
    -- Rules   : R1, R2, R3, R4
    -- ---------------------------------------
    FUNCTION can_enroll(
        p_student_id IN NUMBER,
        p_course_id IN NUMBER
    ) RETURN VARCHAR2
    IS
        v_status STUDENTS.STATUS%TYPE;
        v_gpa STUDENTS.GPA%TYPE;
        v_course_code COURSES.COURSE_CODE%TYPE;
        v_enrollment_count NUMBER;
    BEGIN

        -- Check whether student exists.
        BEGIN
            SELECT status, gpa
            INTO v_status, v_gpa
            FROM students
            WHERE student_id = p_student_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RETURN 'STUDENT NOT FOUND';
        END;

        -- R1: Student must be active.
        IF v_status IS NULL OR
           v_status <> reg_constants_pkg.c_student_status_active THEN
            RETURN 'STUDENT NOT ACTIVE';
        END IF;

        -- Check whether course exists.
        BEGIN
            SELECT course_code
            INTO v_course_code
            FROM courses
            WHERE course_id = p_course_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RETURN 'COURSE NOT FOUND';
        END;

        -- R2: Student cannot enroll twice.
        SELECT COUNT(*)
        INTO v_enrollment_count
        FROM enrollments
        WHERE student_id = p_student_id
          AND course_id = p_course_id;

        IF v_enrollment_count > 0 THEN
            RETURN 'ALREADY ENROLLED';
        END IF;

        -- R3: Course must have available seats.
        IF reg_util_pkg.seats_left(p_course_id) <= 0 THEN
            RETURN 'COURSE FULL';
        END IF;

        -- R4: 500-level courses require GPA 3.0.
        IF SUBSTR(v_course_code, 3, 1) = '5'
           AND NVL(v_gpa, 0) <
               reg_constants_pkg.c_min_gpa_500 THEN
            RETURN 'GPA TOO LOW';
        END IF;

        RETURN 'OK';

    END can_enroll;


    -- ---------------------------------------
    -- Procedure: log_action
    -- Purpose  : Records an action in the log.
    -- Parameters: action, student, course,
    --             details.
    -- Rule     : R8, R9
    -- ---------------------------------------
    PROCEDURE log_action(
        p_action IN VARCHAR2,
        p_student_id IN NUMBER,
        p_course_id IN NUMBER,
        p_details IN VARCHAR2
    )
    IS
    BEGIN
        INSERT INTO registrar_log(
            log_id,
            action,
            student_id,
            course_id,
            details
        )
        VALUES(
            registrar_log_seq.NEXTVAL,
            p_action,
            p_student_id,
            p_course_id,
            p_details
        );
    END log_action;


    -- ---------------------------------------
    -- Procedure: enroll_student (course ID)
    -- Purpose  : Enrolls a student using ID.
    -- Parameters: student ID, course ID,
    --             result message.
    -- Rules    : R1, R2, R3, R4, R8, R9
    -- ---------------------------------------
    PROCEDURE enroll_student(
        p_student_id IN NUMBER,
        p_course_id IN NUMBER,
        p_message OUT VARCHAR2
    )
    IS
        v_result VARCHAR2(100);
        v_name VARCHAR2(150);
        v_course_code COURSES.COURSE_CODE%TYPE;
    BEGIN

        v_result := can_enroll(p_student_id, p_course_id);

        IF v_result = 'OK' THEN

            v_name := reg_util_pkg.student_name(p_student_id);

            SELECT course_code
            INTO v_course_code
            FROM courses
            WHERE course_id = p_course_id;

            INSERT INTO enrollments(
                enrollment_id,
                student_id,
                course_id,
                enrollment_date,
                grade,
                score,
                status
            )
            VALUES(
                enrollment_seq.NEXTVAL,
                p_student_id,
                p_course_id,
                SYSDATE,
                NULL,
                NULL,
                reg_constants_pkg.c_enrollment_status_active
            );

            log_action(
                reg_constants_pkg.c_log_enroll,
                p_student_id,
                p_course_id,
                'Student enrolled in ' || v_course_code
            );

            v_students_enrolled := v_students_enrolled + 1;

            p_message := 'Enrolled: ' || v_name ||
                         ' in ' || v_course_code ||
                         ' (' || v_current_semester || ')';

        ELSE

            log_action(
                reg_constants_pkg.c_log_enroll_rejected,
                p_student_id,
                p_course_id,
                v_result
            );

            v_enrollments_rejected :=
                v_enrollments_rejected + 1;

            p_message := 'Rejected: ' || v_result;

        END IF;

    END enroll_student;


    -- ---------------------------------------
    -- Procedure: enroll_student (course code)
    -- Purpose  : Finds course ID using code
    --             and calls the ID version.
    -- Parameters: student ID, course code,
    --             result message.
    -- Rules    : R1, R2, R3, R4, R8, R9
    -- ---------------------------------------
    PROCEDURE enroll_student(
        p_student_id IN NUMBER,
        p_course_code IN VARCHAR2,
        p_message OUT VARCHAR2
    )
    IS
        v_course_id COURSES.COURSE_ID%TYPE;
    BEGIN

        BEGIN
            SELECT course_id
            INTO v_course_id
            FROM courses
            WHERE course_code = p_course_code;

        EXCEPTION
            WHEN NO_DATA_FOUND THEN

                log_action(
                    reg_constants_pkg.c_log_enroll_rejected,
                    p_student_id,
                    NULL,
                    'COURSE NOT FOUND: ' || p_course_code
                );

                v_enrollments_rejected :=
                    v_enrollments_rejected + 1;

                p_message := 'Rejected: COURSE NOT FOUND';
                RETURN;
        END;

        -- Reuse the course ID version.
        enroll_student(
            p_student_id,
            v_course_id,
            p_message
        );

    END enroll_student;


    -- ---------------------------------------
    -- Procedure: record_score
    -- Purpose  : Validates, rounds and saves
    --             a student's course score.
    -- Parameters: enrollment ID, score,
    --             result message.
    -- Rules    : R5, R6, R8, R9
    -- ---------------------------------------
    PROCEDURE record_score(
        p_enrollment_id IN NUMBER,
        p_score IN NUMBER,
        p_message OUT VARCHAR2
    )
    IS
        v_student_id ENROLLMENTS.STUDENT_ID%TYPE;
        v_course_id ENROLLMENTS.COURSE_ID%TYPE;
        v_old_score ENROLLMENTS.SCORE%TYPE;
        v_new_score NUMBER;
        v_grade ENROLLMENTS.GRADE%TYPE;
    BEGIN

        -- Find the enrollment.
        BEGIN
            SELECT student_id, course_id, score
            INTO v_student_id, v_course_id, v_old_score
            FROM enrollments
            WHERE enrollment_id = p_enrollment_id;

        EXCEPTION
            WHEN NO_DATA_FOUND THEN

                log_action(
                    reg_constants_pkg.c_log_score_rejected,
                    NULL,
                    NULL,
                    'Enrollment not found: ' || p_enrollment_id
                );

                v_scores_rejected := v_scores_rejected + 1;

                p_message := 'Rejected: Enrollment not found';
                RETURN;
        END;

        -- R5: Validate score range.
        IF p_score IS NULL OR
           p_score < reg_constants_pkg.c_score_min OR
           p_score > reg_constants_pkg.c_score_max THEN

            log_action(
                reg_constants_pkg.c_log_score_rejected,
                v_student_id,
                v_course_id,
                'Invalid score: ' ||
                NVL(TO_CHAR(p_score), 'NULL')
            );

            v_scores_rejected := v_scores_rejected + 1;

            p_message := 'Rejected: Score must be between ' ||
                         reg_constants_pkg.c_score_min ||
                         ' and ' ||
                         reg_constants_pkg.c_score_max;

            RETURN;
        END IF;

        -- Round score and calculate grade.
        v_new_score := reg_util_pkg.round_score(p_score);

        v_grade := reg_util_pkg.letter_grade(v_new_score);

        -- Save the score.
        UPDATE enrollments
        SET score = v_new_score,
            grade = v_grade
        WHERE enrollment_id = p_enrollment_id;

        log_action(
            reg_constants_pkg.c_log_score,
            v_student_id,
            v_course_id,
            'Old score: ' || NVL(TO_CHAR(v_old_score), 'NULL') ||
            ', New score: ' || TO_CHAR(v_new_score) ||
            ', Grade: ' || v_grade
        );

        v_scores_saved := v_scores_saved + 1;

        p_message := 'Score saved: ' ||
                     TO_CHAR(v_new_score) ||
                     ' (' || v_grade || ')';

    END record_score;


    -- ---------------------------------------
    -- Procedure: recalculate_gpa
    -- Purpose  : Recalculates a student's GPA.
    -- Parameters: student ID, old GPA, new GPA.
    -- Rule     : R7, R8, R9
    -- ---------------------------------------
    PROCEDURE recalculate_gpa(
        p_student_id IN NUMBER,
        p_old_gpa OUT NUMBER,
        p_new_gpa OUT NUMBER
    )
    IS
        v_average NUMBER;
    BEGIN

        -- Get current GPA.
        BEGIN
            SELECT gpa
            INTO p_old_gpa
            FROM students
            WHERE student_id = p_student_id;

        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                p_old_gpa := NULL;
                p_new_gpa := NULL;
                RETURN;
        END;

        -- Calculate average of graded scores.
        SELECT ROUND(AVG(score), 2)
        INTO v_average
        FROM enrollments
        WHERE student_id = p_student_id
          AND score IS NOT NULL;

        -- Keep old GPA if no graded courses exist.
        IF v_average IS NULL THEN
            p_new_gpa := p_old_gpa;
            RETURN;
        END IF;

        -- Apply GPA formula.
        p_new_gpa := ROUND(
            LEAST(
                v_average / reg_constants_pkg.c_gpa_divisor,
                reg_constants_pkg.c_max_gpa
            ),
            2
        );

        -- Update only if GPA changed.
        IF NVL(p_old_gpa, -1) <> p_new_gpa THEN

            UPDATE students
            SET gpa = p_new_gpa
            WHERE student_id = p_student_id;

            log_action(
                reg_constants_pkg.c_log_gpa_update,
                p_student_id,
                NULL,
                'Old GPA: ' || NVL(TO_CHAR(p_old_gpa), 'NULL') ||
                ', New GPA: ' || TO_CHAR(p_new_gpa)
            );

            v_gpas_updated := v_gpas_updated + 1;

        END IF;

    END recalculate_gpa;


    -- ---------------------------------------
    -- Procedure: print_session_summary
    -- Purpose  : Displays current session
    --             activity counters.
    -- ---------------------------------------
    PROCEDURE print_session_summary
    IS
    BEGIN
        DBMS_OUTPUT.PUT_LINE('REGISTRAR SESSION SUMMARY');
        DBMS_OUTPUT.PUT_LINE('Session started: ' ||
                             TO_CHAR(v_session_start));

        DBMS_OUTPUT.PUT_LINE('Students enrolled: ' ||
                             v_students_enrolled);

        DBMS_OUTPUT.PUT_LINE('Enrollments rejected: ' ||
                             v_enrollments_rejected);

        DBMS_OUTPUT.PUT_LINE('Scores saved: ' ||
                             v_scores_saved);

        DBMS_OUTPUT.PUT_LINE('Scores rejected: ' ||
                             v_scores_rejected);

        DBMS_OUTPUT.PUT_LINE('GPAs updated: ' ||
                             v_gpas_updated);
    END print_session_summary;


    -- ---------------------------------------
    -- Procedure: reset_session
    -- Purpose  : Resets all session counters.
    -- ---------------------------------------
    PROCEDURE reset_session
    IS
    BEGIN
        v_students_enrolled := 0;
        v_enrollments_rejected := 0;
        v_scores_saved := 0;
        v_scores_rejected := 0;
        v_gpas_updated := 0;

        DBMS_OUTPUT.PUT_LINE('Session counters reset.');
    END reset_session;


    -- ---------------------------------------
    -- Package initialization section
    -- Purpose: Runs once when package is first
    --          referenced in a database session.
    -- ---------------------------------------
BEGIN

    v_session_start := SYSTIMESTAMP;

    SELECT MAX(semester)
    INTO v_current_semester
    FROM courses;

    DBMS_OUTPUT.PUT_LINE(
        'registrar_pkg loaded for ' ||
        NVL(v_current_semester, 'Unknown semester')
    );

END registrar_pkg;
/
// VERIFICATION //
SET SERVEROUTPUT ON;

BEGIN
    registrar_pkg.print_session_summary;
END;
/
/*2. Test enrollment using course ID*/
DECLARE
    v_message VARCHAR2(200);
BEGIN
    registrar_pkg.enroll_student(1010, 103, v_message);
    DBMS_OUTPUT.PUT_LINE(v_message);
END;
/
/*3. Test enrollment using course code*/
DECLARE
    v_message VARCHAR2(200);
BEGIN
    registrar_pkg.enroll_student(1001, 'CS101', v_message);
    DBMS_OUTPUT.PUT_LINE(v_message);
END;
/