-- ============================================================
-- ASSIGNMENT 5: REGISTRAR MODULE 2.0
-- FILE: 05_report_pkg.sql
-- PURPOSE: Generate tuition, student transcript, and course
-- reports using reusable registrar utility functions.
-- ============================================================


-- ============================================================
-- PACKAGE SPECIFICATION
-- PUBLIC FUNCTIONS AND PROCEDURES
-- ============================================================

CREATE OR REPLACE PACKAGE report_pkg AS

    -- Calculate tuition for a student.
    FUNCTION tuition_for_student(
        p_student_id IN NUMBER
    ) RETURN NUMBER;

    -- Calculate tuition based on total credits.
    FUNCTION tuition_for_credits(
        p_credits IN NUMBER
    ) RETURN NUMBER;

    -- Display a student's academic transcript.
    PROCEDURE student_transcript(
        p_student_id IN NUMBER
    );

    -- Display course reports, optionally filtered by department.
    PROCEDURE course_report(
        p_department IN VARCHAR2 DEFAULT NULL
    );

END report_pkg;
/

-- ============================================================
-- PACKAGE BODY
-- IMPLEMENTATION
-- ============================================================

CREATE OR REPLACE PACKAGE BODY report_pkg AS


    -- --------------------------------------------------------
    -- FUNCTION: TUITION_FOR_CREDITS
    -- PURPOSE: Calculate tuition using the number of credits.
    -- PARAMETER: p_credits - total registered credits.
    -- --------------------------------------------------------

    FUNCTION tuition_for_credits(
        p_credits IN NUMBER
    ) RETURN NUMBER
    IS
    BEGIN
        RETURN NVL(p_credits, 0) *
               reg_constants_pkg.c_tuition_per_credit;
    END tuition_for_credits;


    -- --------------------------------------------------------
    -- FUNCTION: TUITION_FOR_STUDENT
    -- PURPOSE: Calculate tuition for a student's active courses.
    -- PARAMETER: p_student_id - student's unique ID.
    -- RULE: Calls tuition_for_credits.
    -- --------------------------------------------------------

    FUNCTION tuition_for_student(
        p_student_id IN NUMBER
    ) RETURN NUMBER
    IS
        v_total_credits NUMBER;
    BEGIN

        SELECT NVL(SUM(c.credits), 0)
        INTO v_total_credits
        FROM enrollments e
        JOIN courses c
            ON e.course_id = c.course_id
        WHERE e.student_id = p_student_id
          AND e.status = reg_constants_pkg.c_enrollment_active;

        RETURN tuition_for_credits(v_total_credits);

    END tuition_for_student;


    -- --------------------------------------------------------
    -- PROCEDURE: STUDENT_TRANSCRIPT
    -- PURPOSE: Display a student's academic transcript.
    -- PARAMETER: p_student_id - student's unique ID.
    -- --------------------------------------------------------

    PROCEDURE student_transcript(
        p_student_id IN NUMBER
    )
    IS
        v_student_name VARCHAR2(200);
        v_student_gpa NUMBER;
        v_total_credits NUMBER := 0;
        v_tuition NUMBER;

        CURSOR c_transcript IS
            SELECT
                c.course_code,
                c.course_name,
                c.credits,
                e.score,
                e.grade,
                e.status
            FROM enrollments e
            JOIN courses c
                ON e.course_id = c.course_id
            WHERE e.student_id = p_student_id
            ORDER BY c.course_code;

    BEGIN

        SELECT reg_util_pkg.student_name(p_student_id), gpa
        INTO v_student_name, v_student_gpa
        FROM students
        WHERE student_id = p_student_id;

        DBMS_OUTPUT.PUT_LINE('========================================');
        DBMS_OUTPUT.PUT_LINE('STUDENT ACADEMIC TRANSCRIPT');
        DBMS_OUTPUT.PUT_LINE('========================================');

        DBMS_OUTPUT.PUT_LINE(
            'Student ID: ' || p_student_id
        );

        DBMS_OUTPUT.PUT_LINE(
            'Student Name: ' || v_student_name
        );

        DBMS_OUTPUT.PUT_LINE('----------------------------------------');
        DBMS_OUTPUT.PUT_LINE('COURSE DETAILS');
        DBMS_OUTPUT.PUT_LINE('----------------------------------------');

        FOR r IN c_transcript LOOP

            DBMS_OUTPUT.PUT_LINE(
                'Course: ' || r.course_code ||
                ' - ' || r.course_name
            );

            DBMS_OUTPUT.PUT_LINE(
                'Credits: ' || r.credits
            );

            IF r.score IS NULL THEN

                DBMS_OUTPUT.PUT_LINE(
                    'Score: Not graded'
                );

                DBMS_OUTPUT.PUT_LINE(
                    'Grade: Not graded'
                );

            ELSE

                DBMS_OUTPUT.PUT_LINE(
                    'Score: ' || TO_CHAR(r.score)
                );

                DBMS_OUTPUT.PUT_LINE(
                    'Grade: ' || reg_util_pkg.letter_grade(r.score)
                );

            END IF;

            DBMS_OUTPUT.PUT_LINE(
                'Status: ' || r.status
            );

            DBMS_OUTPUT.PUT_LINE('----------------------------------------');

            IF r.status = reg_constants_pkg.c_enrollment_active THEN
                v_total_credits := v_total_credits + r.credits;
            END IF;

        END LOOP;

        v_tuition := tuition_for_credits(v_total_credits);

        DBMS_OUTPUT.PUT_LINE(
            'Total Credits: ' || v_total_credits
        );

        DBMS_OUTPUT.PUT_LINE(
            'Current GPA: ' || TO_CHAR(v_student_gpa)
        );

        DBMS_OUTPUT.PUT_LINE(
            'Tuition: ' || reg_util_pkg.format_rwf(v_tuition)
        );

        DBMS_OUTPUT.PUT_LINE('========================================');

    END student_transcript;


    -- --------------------------------------------------------
    -- PROCEDURE: COURSE_REPORT
    -- PURPOSE: Display course information and grade distribution.
    -- PARAMETER: p_department - optional department filter.
    -- DESIGN: Explicit outer cursor and parameterized inner cursor.
    -- --------------------------------------------------------

    PROCEDURE course_report(
        p_department IN VARCHAR2 DEFAULT NULL
    )
    IS

        -- Explicit outer cursor for courses.
        CURSOR c_courses IS
            SELECT
                course_id,
                course_code,
                course_name,
                credits,
                max_students,
                department
            FROM courses
            WHERE p_department IS NULL
               OR UPPER(department) = UPPER(TRIM(p_department))
            ORDER BY course_code;


        -- Parameterized inner cursor for course enrollments.
        CURSOR c_enrollments(
            p_course_id NUMBER
        ) IS
            SELECT score
            FROM enrollments
            WHERE course_id = p_course_id;


        v_course c_courses%ROWTYPE;

        v_grade_a NUMBER;
        v_grade_b NUMBER;
        v_grade_c NUMBER;
        v_grade_d NUMBER;
        v_grade_f NUMBER;
        v_ungraded NUMBER;

        v_seats_left NUMBER;

    BEGIN

        DBMS_OUTPUT.PUT_LINE('========================================');
        DBMS_OUTPUT.PUT_LINE('COURSE REGISTRATION REPORT');
        DBMS_OUTPUT.PUT_LINE('========================================');

        -- Explicitly open the outer cursor.
        OPEN c_courses;

        LOOP

            FETCH c_courses INTO v_course;

            EXIT WHEN c_courses%NOTFOUND;

            v_grade_a := 0;
            v_grade_b := 0;
            v_grade_c := 0;
            v_grade_d := 0;
            v_grade_f := 0;
            v_ungraded := 0;

            v_seats_left :=
                reg_util_pkg.seats_left(v_course.course_id);

            DBMS_OUTPUT.PUT_LINE('----------------------------------------');

            DBMS_OUTPUT.PUT_LINE(
                'Course Code: ' || v_course.course_code
            );

            DBMS_OUTPUT.PUT_LINE(
                'Course Name: ' || v_course.course_name
            );

            DBMS_OUTPUT.PUT_LINE(
                'Department: ' || v_course.department
            );

            DBMS_OUTPUT.PUT_LINE(
                'Credits: ' || v_course.credits
            );

            DBMS_OUTPUT.PUT_LINE(
                'Available Seats: ' || v_seats_left
            );

            -- Process enrollments using the parameterized cursor.
            FOR r IN c_enrollments(v_course.course_id) LOOP

                IF r.score IS NULL THEN

                    v_ungraded := v_ungraded + 1;

                ELSE

                    CASE reg_util_pkg.letter_grade(r.score)

                        WHEN 'A' THEN
                            v_grade_a := v_grade_a + 1;

                        WHEN 'B' THEN
                            v_grade_b := v_grade_b + 1;

                        WHEN 'C' THEN
                            v_grade_c := v_grade_c + 1;

                        WHEN 'D' THEN
                            v_grade_d := v_grade_d + 1;

                        WHEN 'F' THEN
                            v_grade_f := v_grade_f + 1;

                    END CASE;

                END IF;

            END LOOP;

            DBMS_OUTPUT.PUT_LINE('GRADE DISTRIBUTION');
            DBMS_OUTPUT.PUT_LINE('A: ' || v_grade_a);
            DBMS_OUTPUT.PUT_LINE('B: ' || v_grade_b);
            DBMS_OUTPUT.PUT_LINE('C: ' || v_grade_c);
            DBMS_OUTPUT.PUT_LINE('D: ' || v_grade_d);
            DBMS_OUTPUT.PUT_LINE('F: ' || v_grade_f);
            DBMS_OUTPUT.PUT_LINE('Ungraded: ' || v_ungraded);

        END LOOP;

        -- Explicitly close the outer cursor.
        CLOSE c_courses;

        DBMS_OUTPUT.PUT_LINE('========================================');
        DBMS_OUTPUT.PUT_LINE('END OF COURSE REPORT');
        DBMS_OUTPUT.PUT_LINE('========================================');

    EXCEPTION
        WHEN OTHERS THEN

            IF c_courses%ISOPEN THEN
                CLOSE c_courses;
            END IF;

            RAISE;

    END course_report;

END report_pkg;
/

-- ============================================================
-- END OF REPORT_PKG
-- ============================================================