
3.1 The specification.


-- ===========================================
-- PACKAGE : registrar_pkg
-- Purpose : Manage student enrollment, scores,
--           GPA recalculation and session activity.
-- Public  : enroll_student (2 overloads),
--           record_score, recalculate_gpa,
--           print_session_summary, reset_session
-- Author  : Umuhoza Chanisse | ID: 27769
-- ===========================================

CREATE OR REPLACE PACKAGE registrar_pkg AS

    PROCEDURE enroll_student(
        p_student_id IN NUMBER,
        p_course_id  IN NUMBER,
        p_message    OUT VARCHAR2
    );

    PROCEDURE enroll_student(
        p_student_id  IN NUMBER,
        p_course_code IN VARCHAR2,
        p_message     OUT VARCHAR2
    );

    PROCEDURE record_score(
        p_enrollment_id IN NUMBER,
        p_score         IN NUMBER,
        p_message       OUT VARCHAR2
    );

    PROCEDURE recalculate_gpa(
        p_student_id IN NUMBER,
        p_old_gpa    OUT NUMBER,
        p_new_gpa    OUT NUMBER
    );

    PROCEDURE print_session_summary;

    PROCEDURE reset_session;

END registrar_pkg;
/

SELECT object_name, object_type, status
FROM user_objects
WHERE object_name = 'REGISTRAR_PKG';











3.2 Private routines.

 

-- =========================================================
-- PACKAGE : REGISTRAR_PKG
-- Purpose : Student enrollment, score recording and GPA
--           management with session reporting
-- Public  : enroll_student (2 versions), record_score,
--           recalculate_gpa, print_session_summary,
--           reset_session
-- Private : can_enroll, log_action
-- Author  : Umuhoza Chanisse | ID: 27769
-- =========================================================

CREATE OR REPLACE PACKAGE BODY registrar_pkg AS

    -- =====================================================
    -- PRIVATE SESSION VARIABLES
    -- =====================================================

    v_students_enrolled    NUMBER := 0;
    v_enrollments_rejected NUMBER := 0;
    v_scores_saved         NUMBER := 0;
    v_scores_rejected      NUMBER := 0;
    v_gpas_updated         NUMBER := 0;

    v_session_start        TIMESTAMP WITH TIME ZONE := SYSTIMESTAMP;
    v_current_semester     VARCHAR2(50);


    -- =====================================================
    -- PRIVATE FUNCTION: can_enroll
    -- Purpose : Validate whether a student can enroll
    -- Parameters:
    --   p_student_id - Student ID
    --   p_course_id  - Course ID
    -- Returns : 'OK' or the first failed validation rule
    -- Rules   : R1, R2, R3, R4
    -- =====================================================

    FUNCTION can_enroll(
        p_student_id IN NUMBER,
        p_course_id  IN NUMBER
    ) RETURN VARCHAR2
    IS
        v_student_status STUDENTS.STATUS%TYPE;
        v_student_gpa    STUDENTS.GPA%TYPE;
        v_course_code    COURSES.COURSE_CODE%TYPE;
        v_seats_left     NUMBER;
        v_duplicate      NUMBER;
        v_course_level   NUMBER;
    BEGIN

        -- Rule 1: Student must exist
        BEGIN
            SELECT status, gpa
            INTO v_student_status, v_student_gpa
            FROM students
            WHERE student_id = p_student_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RETURN 'STUDENT NOT FOUND';
        END;

        -- Rule 2: Student must be Active
        IF NVL(UPPER(v_student_status), 'INACTIVE')
           <> UPPER(reg_constants_pkg.c_student_status_active)
        THEN
            RETURN 'STUDENT NOT ACTIVE';
        END IF;

        -- Rule 3: Course must exist
        BEGIN
            SELECT course_code
            INTO v_course_code
            FROM courses
            WHERE course_id = p_course_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RETURN 'COURSE NOT FOUND';
        END;

        -- Rule 4: Student must not already be enrolled
        SELECT COUNT(*)
        INTO v_duplicate
        FROM enrollments
        WHERE student_id = p_student_id
          AND course_id = p_course_id
          AND UPPER(status) =
              UPPER(reg_constants_pkg.c_enrollment_status_active);

        IF v_duplicate > 0 THEN
            RETURN 'ALREADY ENROLLED';
        END IF;

        -- Rule 5: Course must have available seats
        v_seats_left := reg_util_pkg.seats_left(p_course_id);

        IF NVL(v_seats_left, 0) <= 0 THEN
            RETURN 'COURSE FULL';
        END IF;

        -- Rule 6: Level 500 courses require GPA >= 3.0
        v_course_level :=
            TO_NUMBER(REGEXP_SUBSTR(v_course_code, '[0-9]+'));

        IF v_course_level >= 500
           AND NVL(v_student_gpa, 0) <
               reg_constants_pkg.c_min_gpa_500
        THEN
            RETURN 'GPA TOO LOW';
        END IF;

        RETURN 'OK';

    END can_enroll;


    -- =====================================================
    -- PRIVATE PROCEDURE: log_action
    -- Purpose : Record an action in REGISTRAR_LOG
    -- Parameters:
    --   p_action     - Action name
    --   p_student_id - Student ID
    --   p_course_id  - Course ID
    --   p_details    - Action description
    -- Rule    : R8
    -- =====================================================

    PROCEDURE log_action(
        p_action     IN VARCHAR2,
        p_student_id IN NUMBER,
        p_course_id  IN NUMBER,
        p_details    IN VARCHAR2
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


    -- =====================================================
    -- PUBLIC PROCEDURE: enroll_student (NUMBER VERSION)
    -- Purpose : Enroll a student using a course ID
    -- Parameters:
    --   p_student_id - Student ID
    --   p_course_id  - Course ID
    --   p_message    - Result message
    -- Rules   : R1, R2, R3, R4, R8
    -- =====================================================

    PROCEDURE enroll_student(
        p_student_id IN NUMBER,
        p_course_id  IN NUMBER,
        p_message    OUT VARCHAR2
    )
    IS
        v_validation VARCHAR2(50);
    BEGIN

        v_validation := can_enroll(p_student_id, p_course_id);

        IF v_validation <> 'OK' THEN

            v_enrollments_rejected := v_enrollments_rejected + 1;

            log_action(
                reg_constants_pkg.c_log_enroll_rejected,
                p_student_id,
                p_course_id,
                v_validation
            );

            p_message := 'Enrollment rejected: ' || v_validation;

        ELSE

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
                reg_constants_pkg.c_enrollment_status_active
            );

            v_students_enrolled := v_students_enrolled + 1;

            log_action(
                reg_constants_pkg.c_log_enroll,
                p_student_id,
                p_course_id,
                'Student successfully enrolled'
            );

            p_message := 'Enrollment successful';

        END IF;

    END enroll_student;


    -- =====================================================
    -- PUBLIC PROCEDURE: enroll_student (VARCHAR2 VERSION)
    -- Purpose : Enroll a student using a course code
    -- Parameters:
    --   p_student_id - Student ID
    --   p_course_code - Course code
    --   p_message    - Result message
    -- Rule    : Uses the NUMBER version for enrollment
    -- =====================================================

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
            WHERE UPPER(course_code) = UPPER(TRIM(p_course_code));

        EXCEPTION
            WHEN NO_DATA_FOUND THEN

                v_enrollments_rejected :=
                    v_enrollments_rejected + 1;

                log_action(
                    reg_constants_pkg.c_log_enroll_rejected,
                    p_student_id,
                    NULL,
                    'COURSE NOT FOUND: ' || p_course_code
                );

                p_message := 'Enrollment rejected: COURSE NOT FOUND';

                RETURN;
        END;

        -- Call the NUMBER version.
        -- Enrollment logic is not duplicated.
        enroll_student(
            p_student_id,
            v_course_id,
            p_message
        );

    END enroll_student;


    -- =====================================================
    -- PUBLIC PROCEDURE: record_score
    -- Purpose : Record and grade a student's score
    -- Parameters:
    --   p_enrollment_id - Enrollment ID
    --   p_score         - Score to record
    --   p_message       - Result message
    -- Rules   : R5, R6, R8
    -- =====================================================

    PROCEDURE record_score(
        p_enrollment_id IN NUMBER,
        p_score         IN NUMBER,
        p_message       OUT VARCHAR2
    )
    IS
        v_student_id  ENROLLMENTS.STUDENT_ID%TYPE;
        v_course_id   ENROLLMENTS.COURSE_ID%TYPE;
        v_status      ENROLLMENTS.STATUS%TYPE;
        v_rounded     NUMBER;
        v_grade       VARCHAR2(2);
        v_score_text  VARCHAR2(30);
    BEGIN

        -- Find the enrollment
        BEGIN
            SELECT student_id, course_id, status
            INTO v_student_id, v_course_id, v_status
            FROM enrollments
            WHERE enrollment_id = p_enrollment_id;

        EXCEPTION
            WHEN NO_DATA_FOUND THEN

                v_scores_rejected := v_scores_rejected + 1;

                log_action(
                    reg_constants_pkg.c_log_score_rejected,
                    NULL,
                    NULL,
                    'Enrollment not found: ' || p_enrollment_id
                );

                p_message := 'Score rejected: ENROLLMENT NOT FOUND';

                RETURN;
        END;

        -- Only Active enrollments can receive scores
        IF UPPER(v_status) <>
           UPPER(reg_constants_pkg.c_enrollment_status_active)
        THEN

            v_scores_rejected := v_scores_rejected + 1;

            log_action(
                reg_constants_pkg.c_log_score_rejected,
                v_student_id,
                v_course_id,
                'Enrollment is not Active'
            );

            p_message := 'Score rejected: ENROLLMENT NOT ACTIVE';

            RETURN;
        END IF;

        -- Rule 5: Validate score range
        IF p_score IS NULL
           OR p_score < reg_constants_pkg.c_score_min
           OR p_score > reg_constants_pkg.c_score_max
        THEN

            v_scores_rejected := v_scores_rejected + 1;

            log_action(
                reg_constants_pkg.c_log_score_rejected,
                v_student_id,
                v_course_id,
                'Invalid score: ' || NVL(TO_CHAR(p_score), 'NULL')
            );

            p_message := 'Score rejected: SCORE MUST BE BETWEEN 0 AND 100';

            RETURN;
        END IF;

        -- Round score to nearest 0.5
        v_rounded := reg_util_pkg.round_score(p_score);

        -- Rule 6: Calculate letter grade
        v_grade := reg_util_pkg.letter_grade(v_rounded);

        UPDATE enrollments
        SET score = v_rounded,
            grade = v_grade
        WHERE enrollment_id = p_enrollment_id;

        v_scores_saved := v_scores_saved + 1;

        v_score_text :=
            RTRIM(
                RTRIM(
                    TO_CHAR(
                        v_rounded,
                        'FM999999990D9',
                        'NLS_NUMERIC_CHARACTERS = ''.,'''
                    ),
                    '0'
                ),
                '.'
            );

        log_action(
            reg_constants_pkg.c_log_score,
            v_student_id,
            v_course_id,
            'Score saved: ' || v_score_text || ' (' || v_grade || ')'
        );

        p_message :=
            'Score saved: ' || v_score_text || ' (' || v_grade || ')';

    END record_score;


    -- =====================================================
    -- PUBLIC PROCEDURE: recalculate_gpa
    -- Purpose : Recalculate GPA from graded Active courses
    -- Parameters:
    --   p_student_id - Student ID
    --   p_old_gpa    - Previous GPA
    --   p_new_gpa    - Recalculated GPA
    -- Rules   : R7, R8
    -- =====================================================

    PROCEDURE recalculate_gpa(
        p_student_id IN NUMBER,
        p_old_gpa    OUT NUMBER,
        p_new_gpa    OUT NUMBER
    )
    IS
        v_average_score NUMBER;
    BEGIN

        -- Get the student's current GPA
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

        p_new_gpa := p_old_gpa;

        -- Calculate average of graded Active enrollments
        SELECT AVG(score)
        INTO v_average_score
        FROM enrollments
        WHERE student_id = p_student_id
          AND UPPER(status) =
              UPPER(reg_constants_pkg.c_enrollment_status_active)
          AND score IS NOT NULL;

        -- Do not update GPA if there are no graded courses
        IF v_average_score IS NOT NULL THEN

            p_new_gpa :=
                LEAST(
                    ROUND(
                        v_average_score /
                        reg_constants_pkg.c_gpa_divisor,
                        2
                    ),
                    reg_constants_pkg.c_gpa_max
                );

            UPDATE students
            SET gpa = p_new_gpa
            WHERE student_id = p_student_id;

            v_gpas_updated := v_gpas_updated + 1;

            log_action(
                reg_constants_pkg.c_log_gpa_update,
                p_student_id,
                NULL,
                'GPA changed from ' ||
                NVL(TO_CHAR(p_old_gpa), 'NULL') ||
                ' to ' || TO_CHAR(p_new_gpa)
            );

        END IF;

    END recalculate_gpa;


    -- =====================================================
    -- PUBLIC PROCEDURE: print_session_summary
    -- Purpose : Display registrar session statistics
    -- Parameters: None
    -- =====================================================

    PROCEDURE print_session_summary
    IS
    BEGIN

        DBMS_OUTPUT.PUT_LINE('====================================');
        DBMS_OUTPUT.PUT_LINE('       REGISTRAR SESSION SUMMARY');
        DBMS_OUTPUT.PUT_LINE('====================================');

        DBMS_OUTPUT.PUT_LINE(
            'Semester: ' || NVL(v_current_semester, 'Not available')
        );

        DBMS_OUTPUT.PUT_LINE(
            'Session started: ' ||
            TO_CHAR(v_session_start, 'DD-MON-YYYY HH24:MI:SS')
        );

        DBMS_OUTPUT.PUT_LINE(
            'Students enrolled: ' || v_students_enrolled
        );

        DBMS_OUTPUT.PUT_LINE(
            'Enrollments rejected: ' || v_enrollments_rejected
        );

        DBMS_OUTPUT.PUT_LINE(
            'Scores saved: ' || v_scores_saved
        );

        DBMS_OUTPUT.PUT_LINE(
            'Scores rejected: ' || v_scores_rejected
        );

        DBMS_OUTPUT.PUT_LINE(
            'GPAs updated: ' || v_gpas_updated
        );

        DBMS_OUTPUT.PUT_LINE('====================================');

    END print_session_summary;


    -- =====================================================
    -- PUBLIC PROCEDURE: reset_session
    -- Purpose : Reset session activity counters
    -- Parameters: None
    -- =====================================================

    PROCEDURE reset_session
    IS
    BEGIN

        v_students_enrolled := 0;
        v_enrollments_rejected := 0;
        v_scores_saved := 0;
        v_scores_rejected := 0;
        v_gpas_updated := 0;

        DBMS_OUTPUT.PUT_LINE('Registrar session counters reset.');

    END reset_session;


    -- =====================================================
    -- PACKAGE INITIALIZATION
    -- Purpose : Set current semester and announce loading
    -- =====================================================

BEGIN

    SELECT MIN(semester)
    INTO v_current_semester
    FROM courses;

    DBMS_OUTPUT.PUT_LINE(
        'registrar_pkg loaded for ' ||
        NVL(v_current_semester, 'Unknown semester')
    );

END registrar_pkg;
/











3.3  Public procedures.




-- =========================================================
-- PACKAGE BODY: REGISTRAR_PKG
-- Purpose : Enrollment, score recording and GPA management
-- Public  : enroll_student (2 versions), record_score,
--           recalculate_gpa, print_session_summary,
--           reset_session
-- Private : can_enroll, log_action
-- Rules   : R1-R9
-- Author  : Umuhoza Chanisse | ID: 27769
-- =========================================================

CREATE OR REPLACE PACKAGE BODY registrar_pkg AS

    -- =====================================================
    -- PRIVATE SESSION VARIABLES
    -- =====================================================

    v_students_enrolled     NUMBER := 0;
    v_enrollments_rejected  NUMBER := 0;
    v_scores_saved          NUMBER := 0;
    v_scores_rejected       NUMBER := 0;
    v_gpas_updated          NUMBER := 0;

    v_session_start         TIMESTAMP WITH TIME ZONE := SYSTIMESTAMP;
    v_current_semester      VARCHAR2(50);


    -- =====================================================
    -- PRIVATE FUNCTION: can_enroll
    -- Purpose : Validate whether a student can enroll
    -- Parameters:
    --   p_student_id - Student ID
    --   p_course_id  - Course ID
    -- Returns : 'OK' or the first failed validation rule
    -- Rules   : R1, R2, R3, R4
    -- =====================================================

    FUNCTION can_enroll(
        p_student_id IN NUMBER,
        p_course_id  IN NUMBER
    ) RETURN VARCHAR2
    IS
        v_student_status STUDENTS.STATUS%TYPE;
        v_student_gpa    STUDENTS.GPA%TYPE;
        v_course_code    COURSES.COURSE_CODE%TYPE;
        v_seats_left     NUMBER;
        v_duplicate      NUMBER;
        v_course_level   NUMBER;
    BEGIN

        -- Rule 1: Student must exist
        BEGIN
            SELECT status, gpa
            INTO v_student_status, v_student_gpa
            FROM students
            WHERE student_id = p_student_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RETURN 'STUDENT NOT FOUND';
        END;

        -- Rule 2: Student must be Active
        IF NVL(UPPER(v_student_status), 'INACTIVE')
           <> UPPER(reg_constants_pkg.c_student_status_active)
        THEN
            RETURN 'STUDENT NOT ACTIVE';
        END IF;

        -- Rule 3: Course must exist
        BEGIN
            SELECT course_code
            INTO v_course_code
            FROM courses
            WHERE course_id = p_course_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RETURN 'COURSE NOT FOUND';
        END;

        -- Rule 4: Student must not already be enrolled
        SELECT COUNT(*)
        INTO v_duplicate
        FROM enrollments
        WHERE student_id = p_student_id
          AND course_id = p_course_id
          AND UPPER(status) =
              UPPER(reg_constants_pkg.c_enrollment_status_active);

        IF v_duplicate > 0 THEN
            RETURN 'ALREADY ENROLLED';
        END IF;

        -- Rule 5: Course must have available seats
        v_seats_left := reg_util_pkg.seats_left(p_course_id);

        IF NVL(v_seats_left, 0) <= 0 THEN
            RETURN 'COURSE FULL';
        END IF;

        -- Rule 6: Level 500 courses require GPA >= 3.0
        v_course_level :=
            TO_NUMBER(REGEXP_SUBSTR(v_course_code, '[0-9]+'));

        IF v_course_level >= 500
           AND NVL(v_student_gpa, 0) <
               reg_constants_pkg.c_min_gpa_500
        THEN
            RETURN 'GPA TOO LOW';
        END IF;

        RETURN 'OK';

    END can_enroll;


    -- =====================================================
    -- PRIVATE PROCEDURE: log_action
    -- Purpose : Record registrar activities in REGISTRAR_LOG
    -- Parameters:
    --   p_action     - Action being recorded
    --   p_student_id - Student ID
    --   p_course_id  - Course ID
    --   p_details    - Description of the action
    -- Rule    : R8
    -- =====================================================

    PROCEDURE log_action(
        p_action     IN VARCHAR2,
        p_student_id IN NUMBER,
        p_course_id  IN NUMBER,
        p_details    IN VARCHAR2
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


    -- =====================================================
    -- PUBLIC PROCEDURE: enroll_student (NUMBER VERSION)
    -- Purpose : Enroll a student using a course ID
    -- Parameters:
    --   p_student_id - Student ID
    --   p_course_id  - Course ID
    --   p_message    - Result message
    -- Rules   : R1, R2, R3, R4, R8
    -- =====================================================

    PROCEDURE enroll_student(
        p_student_id IN NUMBER,
        p_course_id  IN NUMBER,
        p_message    OUT VARCHAR2
    )
    IS
        v_validation  VARCHAR2(50);
        v_student_name VARCHAR2(200);
        v_course_code COURSES.COURSE_CODE%TYPE;
        v_semester    COURSES.SEMESTER%TYPE;
    BEGIN

        -- Validate enrollment using the private function
        v_validation := can_enroll(p_student_id, p_course_id);

        IF v_validation <> 'OK' THEN

            v_enrollments_rejected :=
                v_enrollments_rejected + 1;

            log_action(
                reg_constants_pkg.c_log_enroll_rejected,
                p_student_id,
                p_course_id,
                v_validation
            );

            p_message := 'Rejected: ' || v_validation;

            RETURN;
        END IF;

        -- Get course code and semester for the message
        SELECT course_code, semester
        INTO v_course_code, v_semester
        FROM courses
        WHERE course_id = p_course_id;

        -- Get formatted student name using utility package
        v_student_name :=
            reg_util_pkg.student_name(p_student_id);

        -- Insert the enrollment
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
            reg_constants_pkg.c_enrollment_status_active
        );

        v_students_enrolled := v_students_enrolled + 1;

        -- Log successful enrollment
        log_action(
            reg_constants_pkg.c_log_enroll,
            p_student_id,
            p_course_id,
            'Student successfully enrolled'
        );

        -- Required success message
        p_message :=
            'Enrolled: ' || v_student_name ||
            ' in ' || v_course_code ||
            ' (' || v_semester || ')';

    END enroll_student;


    -- =====================================================
    -- PUBLIC PROCEDURE: enroll_student (VARCHAR2 VERSION)
    -- Purpose : Enroll a student using a course code
    -- Parameters:
    --   p_student_id  - Student ID
    --   p_course_code - Course code
    --   p_message     - Result message
    -- Rule    : Reuses the NUMBER version
    -- =====================================================

    PROCEDURE enroll_student(
        p_student_id  IN NUMBER,
        p_course_code IN VARCHAR2,
        p_message     OUT VARCHAR2
    )
    IS
        v_course_id COURSES.COURSE_ID%TYPE;
    BEGIN

        -- Find the course ID from the supplied course code
        BEGIN
            SELECT course_id
            INTO v_course_id
            FROM courses
            WHERE UPPER(course_code) =
                  UPPER(TRIM(p_course_code));

        EXCEPTION
            WHEN NO_DATA_FOUND THEN

                v_enrollments_rejected :=
                    v_enrollments_rejected + 1;

                log_action(
                    reg_constants_pkg.c_log_enroll_rejected,
                    p_student_id,
                    NULL,
                    'COURSE NOT FOUND'
                );

                p_message := 'Rejected: COURSE NOT FOUND';

                RETURN;
        END;

        -- Call the NUMBER version to perform enrollment
        enroll_student(
            p_student_id,
            v_course_id,
            p_message
        );

    END enroll_student;


    -- =====================================================
    -- PUBLIC PROCEDURE: record_score
    -- Purpose : Validate, round and save a student's score
    -- Parameters:
    --   p_enrollment_id - Enrollment ID
    --   p_score         - Score to record
    --   p_message       - Result message
    -- Rules   : R5, R6, R8
    -- =====================================================

    PROCEDURE record_score(
        p_enrollment_id IN NUMBER,
        p_score         IN NUMBER,
        p_message       OUT VARCHAR2
    )
    IS
        v_student_id ENROLLMENTS.STUDENT_ID%TYPE;
        v_course_id  ENROLLMENTS.COURSE_ID%TYPE;
        v_status     ENROLLMENTS.STATUS%TYPE;
        v_rounded    NUMBER;
        v_grade      VARCHAR2(2);
        v_score_text VARCHAR2(30);
    BEGIN

        -- Find the enrollment
        BEGIN
            SELECT student_id, course_id, status
            INTO v_student_id, v_course_id, v_status
            FROM enrollments
            WHERE enrollment_id = p_enrollment_id;

        EXCEPTION
            WHEN NO_DATA_FOUND THEN

                v_scores_rejected := v_scores_rejected + 1;

                log_action(
                    reg_constants_pkg.c_log_score_rejected,
                    NULL,
                    NULL,
                    'ENROLLMENT NOT FOUND'
                );

                p_message := 'Rejected: ENROLLMENT NOT FOUND';

                RETURN;
        END;

        -- Only Active enrollments can receive scores
        IF NVL(UPPER(v_status), 'INACTIVE') <>
           UPPER(reg_constants_pkg.c_enrollment_status_active)
        THEN

            v_scores_rejected := v_scores_rejected + 1;

            log_action(
                reg_constants_pkg.c_log_score_rejected,
                v_student_id,
                v_course_id,
                'ENROLLMENT NOT ACTIVE'
            );

            p_message := 'Rejected: ENROLLMENT NOT ACTIVE';

            RETURN;
        END IF;

        -- Validate the score using shared constants
        IF p_score IS NULL
           OR p_score < reg_constants_pkg.c_score_min
           OR p_score > reg_constants_pkg.c_score_max
        THEN

            v_scores_rejected := v_scores_rejected + 1;

            log_action(
                reg_constants_pkg.c_log_score_rejected,
                v_student_id,
                v_course_id,
                'SCORE MUST BE BETWEEN 0 AND 100'
            );

            p_message := 'Rejected: SCORE MUST BE BETWEEN 0 AND 100';

            RETURN;
        END IF;

        -- Round score using REG_UTIL_PKG
        v_rounded := reg_util_pkg.round_score(p_score);

        -- Calculate letter grade using REG_UTIL_PKG
        v_grade := reg_util_pkg.letter_grade(v_rounded);

        -- Save the score and grade
        UPDATE enrollments
        SET score = v_rounded,
            grade = v_grade
        WHERE enrollment_id = p_enrollment_id;

        v_scores_saved := v_scores_saved + 1;

        -- Format score without unnecessary trailing zero
        v_score_text :=
            RTRIM(
                RTRIM(
                    TO_CHAR(
                        v_rounded,
                        'FM999999990D9',
                        'NLS_NUMERIC_CHARACTERS = ''.,'''
                    ),
                    '0'
                ),
                '.'
            );

        -- Log successful score recording
        log_action(
            reg_constants_pkg.c_log_score,
            v_student_id,
            v_course_id,
            'Score saved: ' || v_score_text || ' (' || v_grade || ')'
        );

        -- Required success message
        p_message :=
            'Score saved: ' || v_score_text || ' (' || v_grade || ')';

    END record_score;


    -- =====================================================
    -- PUBLIC PROCEDURE: recalculate_gpa
    -- Purpose : Recalculate GPA using graded Active courses
    -- Parameters:
    --   p_student_id - Student ID
    --   p_old_gpa    - Previous GPA
    --   p_new_gpa    - New GPA
    -- Rules   : R7, R8
    -- =====================================================

    PROCEDURE recalculate_gpa(
        p_student_id IN NUMBER,
        p_old_gpa    OUT NUMBER,
        p_new_gpa    OUT NUMBER
    )
    IS
        v_average_score NUMBER;
    BEGIN

        -- Retrieve the current GPA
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

        -- Keep the old GPA unless graded courses exist
        p_new_gpa := p_old_gpa;

        -- Calculate average score for graded Active enrollments
        SELECT AVG(score)
        INTO v_average_score
        FROM enrollments
        WHERE student_id = p_student_id
          AND UPPER(status) =
              UPPER(reg_constants_pkg.c_enrollment_status_active)
          AND score IS NOT NULL;

        -- Update GPA only if at least one graded course exists
        IF v_average_score IS NOT NULL THEN

            p_new_gpa :=
                LEAST(
                    ROUND(
                        v_average_score /
                        reg_constants_pkg.c_gpa_divisor,
                        2
                    ),
                    reg_constants_pkg.c_gpa_max
                );

            UPDATE students
            SET gpa = p_new_gpa
            WHERE student_id = p_student_id;

            v_gpas_updated := v_gpas_updated + 1;

            -- Log GPA update
            log_action(
                reg_constants_pkg.c_log_gpa_update,
                p_student_id,
                NULL,
                'GPA changed from ' ||
                NVL(TO_CHAR(p_old_gpa), 'NULL') ||
                ' to ' || TO_CHAR(p_new_gpa)
            );

        END IF;

    END recalculate_gpa;


    -- =====================================================
    -- PUBLIC PROCEDURE: print_session_summary
    -- Purpose : Display registrar session statistics
    -- Parameters: None
    -- =====================================================

    PROCEDURE print_session_summary
    IS
    BEGIN

        DBMS_OUTPUT.PUT_LINE('====================================');
        DBMS_OUTPUT.PUT_LINE('       REGISTRAR SESSION SUMMARY');
        DBMS_OUTPUT.PUT_LINE('====================================');

        DBMS_OUTPUT.PUT_LINE(
            'Semester: ' || NVL(v_current_semester, 'Not available')
        );

        DBMS_OUTPUT.PUT_LINE(
            'Session started: ' ||
            TO_CHAR(v_session_start, 'DD-MON-YYYY HH24:MI:SS')
        );

        DBMS_OUTPUT.PUT_LINE(
            'Students enrolled: ' || v_students_enrolled
        );

        DBMS_OUTPUT.PUT_LINE(
            'Enrollments rejected: ' || v_enrollments_rejected
        );

        DBMS_OUTPUT.PUT_LINE(
            'Scores saved: ' || v_scores_saved
        );

        DBMS_OUTPUT.PUT_LINE(
            'Scores rejected: ' || v_scores_rejected
        );

        DBMS_OUTPUT.PUT_LINE(
            'GPAs updated: ' || v_gpas_updated
        );

        DBMS_OUTPUT.PUT_LINE('====================================');

    END print_session_summary;


    -- =====================================================
    -- PUBLIC PROCEDURE: reset_session
    -- Purpose : Reset session activity counters
    -- Parameters: None
    -- =====================================================

    PROCEDURE reset_session
    IS
    BEGIN

        v_students_enrolled := 0;
        v_enrollments_rejected := 0;
        v_scores_saved := 0;
        v_scores_rejected := 0;
        v_gpas_updated := 0;

        DBMS_OUTPUT.PUT_LINE('Registrar session counters reset.');

    END reset_session;


    -- =====================================================
    -- PACKAGE INITIALIZATION
    -- Purpose : Read current semester and announce loading
    -- =====================================================

BEGIN

    SELECT MIN(semester)
    INTO v_current_semester
    FROM courses;

    DBMS_OUTPUT.PUT_LINE(
        'registrar_pkg loaded for ' ||
        NVL(v_current_semester, 'Unknown semester')
    );

END registrar_pkg;
/









3.4 Session state and initialization. 





-- =========================================================
-- PACKAGE : REGISTRAR_PKG
-- Purpose : Enrollment, score recording and GPA management
-- Public  : enroll_student (2 versions), record_score,
--           recalculate_gpa, print_session_summary,
--           reset_session
-- Private : can_enroll, log_action
-- Rules   : R1-R9
-- Author  : Umuhoza Chanisse | ID: 27769
-- =========================================================

CREATE OR REPLACE PACKAGE BODY registrar_pkg AS

    -- =====================================================
    -- PRIVATE SESSION VARIABLES
    -- These values are maintained separately in each session.
    -- =====================================================

    v_students_enrolled     NUMBER := 0;
    v_enrollments_rejected  NUMBER := 0;
    v_scores_saved          NUMBER := 0;
    v_scores_rejected       NUMBER := 0;
    v_gpas_updated          NUMBER := 0;

    v_session_start         TIMESTAMP WITH TIME ZONE;
    v_current_semester      VARCHAR2(50);


    -- =====================================================
    -- PRIVATE FUNCTION: can_enroll
    -- Purpose : Check whether a student can enroll.
    -- Parameters:
    --   p_student_id - Student ID
    --   p_course_id  - Course ID
    -- Returns : 'OK' or the first failed validation rule.
    -- Rules   : R1, R2, R3, R4
    -- =====================================================

    FUNCTION can_enroll(
        p_student_id IN NUMBER,
        p_course_id  IN NUMBER
    ) RETURN VARCHAR2
    IS
        v_student_status STUDENTS.STATUS%TYPE;
        v_student_gpa    STUDENTS.GPA%TYPE;
        v_course_code    COURSES.COURSE_CODE%TYPE;
        v_seats_left     NUMBER;
        v_duplicate      NUMBER;
        v_course_level   NUMBER;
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

        -- Student must be Active.
        IF NVL(UPPER(v_student_status), 'INACTIVE') <>
           UPPER(reg_constants_pkg.c_student_status_active)
        THEN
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

        -- Student must not already have an Active enrollment.
        SELECT COUNT(*)
        INTO v_duplicate
        FROM enrollments
        WHERE student_id = p_student_id
          AND course_id = p_course_id
          AND UPPER(status) =
              UPPER(reg_constants_pkg.c_enrollment_status_active);

        IF v_duplicate > 0 THEN
            RETURN 'ALREADY ENROLLED';
        END IF;

        -- Course must have available seats.
        v_seats_left := reg_util_pkg.seats_left(p_course_id);

        IF NVL(v_seats_left, 0) <= 0 THEN
            RETURN 'COURSE FULL';
        END IF;

        -- Level 500 courses require a GPA of at least 3.0.
        v_course_level :=
            TO_NUMBER(REGEXP_SUBSTR(v_course_code, '[0-9]+'));

        IF v_course_level >= 500
           AND NVL(v_student_gpa, 0) <
               reg_constants_pkg.c_min_gpa_500
        THEN
            RETURN 'GPA TOO LOW';
        END IF;

        RETURN 'OK';
    END can_enroll;


    -- =====================================================
    -- PRIVATE PROCEDURE: log_action
    -- Purpose : Insert an activity into REGISTRAR_LOG.
    -- Parameters:
    --   p_action     - Activity type
    --   p_student_id - Student ID
    --   p_course_id  - Course ID
    --   p_details    - Activity description
    -- Rule    : R8
    -- =====================================================

    PROCEDURE log_action(
        p_action     IN VARCHAR2,
        p_student_id IN NUMBER,
        p_course_id  IN NUMBER,
        p_details    IN VARCHAR2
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


    -- =====================================================
    -- PUBLIC PROCEDURE: enroll_student (NUMBER VERSION)
    -- Purpose : Enroll a student using a course ID.
    -- Parameters:
    --   p_student_id - Student ID
    --   p_course_id  - Course ID
    --   p_message    - Result message
    -- Rules   : R1, R2, R3, R4, R8
    -- =====================================================

    PROCEDURE enroll_student(
        p_student_id IN NUMBER,
        p_course_id  IN NUMBER,
        p_message    OUT VARCHAR2
    )
    IS
        v_validation   VARCHAR2(50);
        v_student_name VARCHAR2(200);
        v_course_code  COURSES.COURSE_CODE%TYPE;
    BEGIN
        -- Validate the enrollment.
        v_validation := can_enroll(p_student_id, p_course_id);

        IF v_validation <> 'OK' THEN
            v_enrollments_rejected :=
                v_enrollments_rejected + 1;

            log_action(
                reg_constants_pkg.c_log_enroll_rejected,
                p_student_id,
                p_course_id,
                v_validation
            );

            p_message := 'Rejected: ' || v_validation;
            RETURN;
        END IF;

        -- Retrieve the course code.
        SELECT course_code
        INTO v_course_code
        FROM courses
        WHERE course_id = p_course_id;

        -- Retrieve the student name using REG_UTIL_PKG.
        v_student_name :=
            reg_util_pkg.student_name(p_student_id);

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
            reg_constants_pkg.c_enrollment_status_active
        );

        -- Update successful enrollment counter.
        v_students_enrolled := v_students_enrolled + 1;

        -- Record the successful enrollment.
        log_action(
            reg_constants_pkg.c_log_enroll,
            p_student_id,
            p_course_id,
            'Student successfully enrolled'
        );

        -- Use the private semester variable in the message.
        p_message :=
            'Enrolled: ' || v_student_name ||
            ' in ' || v_course_code ||
            ' (' || v_current_semester || ')';

    END enroll_student;


    -- =====================================================
    -- PUBLIC PROCEDURE: enroll_student (VARCHAR2 VERSION)
    -- Purpose : Enroll a student using a course code.
    -- Parameters:
    --   p_student_id  - Student ID
    --   p_course_code - Course code
    --   p_message     - Result message
    -- Rule    : Calls the NUMBER version to avoid
    --           duplicating enrollment logic.
    -- =====================================================

    PROCEDURE enroll_student(
        p_student_id  IN NUMBER,
        p_course_code IN VARCHAR2,
        p_message     OUT VARCHAR2
    )
    IS
        v_course_id COURSES.COURSE_ID%TYPE;
    BEGIN
        -- Find the course ID using the course code.
        BEGIN
            SELECT course_id
            INTO v_course_id
            FROM courses
            WHERE UPPER(course_code) =
                  UPPER(TRIM(p_course_code));

        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                v_enrollments_rejected :=
                    v_enrollments_rejected + 1;

                log_action(
                    reg_constants_pkg.c_log_enroll_rejected,
                    p_student_id,
                    NULL,
                    'COURSE NOT FOUND: ' || p_course_code
                );

                p_message := 'Rejected: COURSE NOT FOUND';
                RETURN;
        END;

        -- Reuse the NUMBER version.
        enroll_student(
            p_student_id,
            v_course_id,
            p_message
        );

    END enroll_student;


    -- =====================================================
    -- PUBLIC PROCEDURE: record_score
    -- Purpose : Validate, round and save a student's score.
    -- Parameters:
    --   p_enrollment_id - Enrollment ID
    --   p_score         - Score to record
    --   p_message       - Result message
    -- Rules   : R5, R6, R8
    -- =====================================================

    PROCEDURE record_score(
        p_enrollment_id IN NUMBER,
        p_score         IN NUMBER,
        p_message       OUT VARCHAR2
    )
    IS
        v_student_id ENROLLMENTS.STUDENT_ID%TYPE;
        v_course_id  ENROLLMENTS.COURSE_ID%TYPE;
        v_status     ENROLLMENTS.STATUS%TYPE;
        v_rounded    NUMBER;
        v_grade      VARCHAR2(2);
        v_score_text VARCHAR2(30);
    BEGIN
        -- Find the enrollment.
        BEGIN
            SELECT student_id, course_id, status
            INTO v_student_id, v_course_id, v_status
            FROM enrollments
            WHERE enrollment_id = p_enrollment_id;

        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                v_scores_rejected := v_scores_rejected + 1;

                log_action(
                    reg_constants_pkg.c_log_score_rejected,
                    NULL,
                    NULL,
                    'ENROLLMENT NOT FOUND'
                );

                p_message := 'Rejected: ENROLLMENT NOT FOUND';
                RETURN;
        END;

        -- Only Active enrollments can receive scores.
        IF NVL(UPPER(v_status), 'INACTIVE') <>
           UPPER(reg_constants_pkg.c_enrollment_status_active)
        THEN
            v_scores_rejected := v_scores_rejected + 1;

            log_action(
                reg_constants_pkg.c_log_score_rejected,
                v_student_id,
                v_course_id,
                'ENROLLMENT NOT ACTIVE'
            );

            p_message := 'Rejected: ENROLLMENT NOT ACTIVE';
            RETURN;
        END IF;

        -- Validate the score using REG_CONSTANTS_PKG.
        IF p_score IS NULL
           OR p_score < reg_constants_pkg.c_score_min
           OR p_score > reg_constants_pkg.c_score_max
        THEN
            v_scores_rejected := v_scores_rejected + 1;

            log_action(
                reg_constants_pkg.c_log_score_rejected,
                v_student_id,
                v_course_id,
                'SCORE MUST BE BETWEEN 0 AND 100'
            );

            p_message :=
                'Rejected: SCORE MUST BE BETWEEN 0 AND 100';

            RETURN;
        END IF;

        -- Round the score using REG_UTIL_PKG.
        v_rounded := reg_util_pkg.round_score(p_score);

        -- Get the letter grade using REG_UTIL_PKG.
        v_grade := reg_util_pkg.letter_grade(v_rounded);

        -- Save the score and grade.
        UPDATE enrollments
        SET score = v_rounded,
            grade = v_grade
        WHERE enrollment_id = p_enrollment_id;

        -- Update successful score counter.
        v_scores_saved := v_scores_saved + 1;

        -- Format the score for the message.
        IF v_rounded = TRUNC(v_rounded) THEN
            v_score_text :=
                TO_CHAR(v_rounded, 'FM999999990');
        ELSE
            v_score_text :=
                TO_CHAR(
                    v_rounded,
                    'FM999999990D0',
                    'NLS_NUMERIC_CHARACTERS = ''.,'''
                );
        END IF;

        -- Record the saved score.
        log_action(
            reg_constants_pkg.c_log_score,
            v_student_id,
            v_course_id,
            'Score saved: ' || v_score_text ||
            ' (' || v_grade || ')'
        );

        -- Required success message.
        p_message :=
            'Score saved: ' || v_score_text ||
            ' (' || v_grade || ')';

    END record_score;


    -- =====================================================
    -- PUBLIC PROCEDURE: recalculate_gpa
    -- Purpose : Recalculate GPA from graded Active courses.
    -- Parameters:
    --   p_student_id - Student ID
    --   p_old_gpa    - Previous GPA
    --   p_new_gpa    - Calculated GPA
    -- Rules   : R7, R8
    -- =====================================================

    PROCEDURE recalculate_gpa(
        p_student_id IN NUMBER,
        p_old_gpa    OUT NUMBER,
        p_new_gpa    OUT NUMBER
    )
    IS
        v_average_score NUMBER;
    BEGIN
        -- Get the student's current GPA.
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

        -- Keep the old GPA if no graded courses exist.
        p_new_gpa := p_old_gpa;

        -- Calculate the average of graded Active enrollments.
        SELECT AVG(score)
        INTO v_average_score
        FROM enrollments
        WHERE student_id = p_student_id
          AND UPPER(status) =
              UPPER(reg_constants_pkg.c_enrollment_status_active)
          AND score IS NOT NULL;

        -- Update GPA only when at least one score exists.
        IF v_average_score IS NOT NULL THEN
            p_new_gpa :=
                LEAST(
                    ROUND(
                        v_average_score /
                        reg_constants_pkg.c_gpa_divisor,
                        2
                    ),
                    reg_constants_pkg.c_gpa_max
                );

            UPDATE students
            SET gpa = p_new_gpa
            WHERE student_id = p_student_id;

            -- Update GPA counter.
            v_gpas_updated := v_gpas_updated + 1;

            -- Record the GPA update.
            log_action(
                reg_constants_pkg.c_log_gpa_update,
                p_student_id,
                NULL,
                'GPA changed from ' ||
                NVL(TO_CHAR(p_old_gpa), 'NULL') ||
                ' to ' || TO_CHAR(p_new_gpa)
            );
        END IF;

    END recalculate_gpa;


    -- =====================================================
    -- PUBLIC PROCEDURE: print_session_summary
    -- Purpose : Display session counters and start time.
    -- Parameters: None
    -- =====================================================

    PROCEDURE print_session_summary
    IS
    BEGIN
        DBMS_OUTPUT.PUT_LINE('====================================');
        DBMS_OUTPUT.PUT_LINE('       REGISTRAR SESSION SUMMARY');
        DBMS_OUTPUT.PUT_LINE('====================================');

        DBMS_OUTPUT.PUT_LINE(
            'Semester: ' ||
            NVL(v_current_semester, 'Not available')
        );

        DBMS_OUTPUT.PUT_LINE(
            'Session started: ' ||
            TO_CHAR(
                v_session_start,
                'DD-MON-YYYY HH24:MI:SS'
            )
        );

        DBMS_OUTPUT.PUT_LINE(
            'Students enrolled: ' || v_students_enrolled
        );

        DBMS_OUTPUT.PUT_LINE(
            'Enrollments rejected: ' || v_enrollments_rejected
        );

        DBMS_OUTPUT.PUT_LINE(
            'Scores saved: ' || v_scores_saved
        );

        DBMS_OUTPUT.PUT_LINE(
            'Scores rejected: ' || v_scores_rejected
        );

        DBMS_OUTPUT.PUT_LINE(
            'GPAs updated: ' || v_gpas_updated
        );

        DBMS_OUTPUT.PUT_LINE('====================================');

    END print_session_summary;


    -- =====================================================
    -- PUBLIC PROCEDURE: reset_session
    -- Purpose : Set all session counters back to zero.
    -- Parameters: None
    -- =====================================================

    PROCEDURE reset_session
    IS
    BEGIN
        v_students_enrolled := 0;
        v_enrollments_rejected := 0;
        v_scores_saved := 0;
        v_scores_rejected := 0;
        v_gpas_updated := 0;

        DBMS_OUTPUT.PUT_LINE(
            'Registrar session counters reset.'
        );

    END reset_session;


-- =========================================================
-- PACKAGE INITIALIZATION SECTION
-- Purpose:
--   1. Record the session start time.
--   2. Read the current semester from COURSES.
--   3. Display the package loading message.
-- =========================================================

BEGIN
    v_session_start := SYSTIMESTAMP;

    SELECT MIN(semester)
    INTO v_current_semester
    FROM courses;

    DBMS_OUTPUT.PUT_LINE(
        'registrar_pkg loaded for ' ||
        NVL(v_current_semester, 'Unknown semester')
    );

END registrar_pkg;
/



