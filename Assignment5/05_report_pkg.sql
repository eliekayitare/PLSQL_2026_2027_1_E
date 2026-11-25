
-- ============================================================
-- Package: REPORT_PKG
-- Purpose: Public interface for tuition calculations,
--          student transcripts, and course reports.
-- Author: Umwali Keza Kenia
-- ============================================================

CREATE OR REPLACE PACKAGE report_pkg AS

    -- Calculate tuition for a student based on Active enrollments.
    FUNCTION tuition_for_student(
        p_student_id IN NUMBER
    ) RETURN NUMBER;

    -- Calculate tuition for a specified number of credits.
    FUNCTION tuition_for_credits(
        p_credits IN NUMBER
    ) RETURN NUMBER;

    -- Display a student's transcript, GPA, credits, and tuition.
    PROCEDURE student_transcript(
        p_student_id IN NUMBER
    );

    -- Display course information and enrollment grade distribution.
    PROCEDURE course_report(
        p_department IN VARCHAR2 DEFAULT NULL
    );

END report_pkg;
/

CREATE OR REPLACE PACKAGE BODY report_pkg AS

    -- --------------------------------------------------------
    -- Function: tuition_for_credits
    -- Purpose: Calculate tuition using the R10 tuition rate.
    -- Parameters: p_credits - number of credits.
    -- Rules: R10.
    -- --------------------------------------------------------
    FUNCTION tuition_for_credits(
        p_credits IN NUMBER
    ) RETURN NUMBER
    IS
    BEGIN
        RETURN NVL(p_credits, 0)
               * reg_constants_pkg.c_tuition_per_credit;
    END tuition_for_credits;


    -- --------------------------------------------------------
    -- Function: tuition_for_student
    -- Purpose: Calculate tuition from a student's Active
    --          enrollments.
    -- Parameters: p_student_id - student identifier.
    -- Rules: R10. Calls tuition_for_credits.
    -- --------------------------------------------------------
    FUNCTION tuition_for_student(
        p_student_id IN NUMBER
    ) RETURN NUMBER
    IS
        v_total_credits NUMBER := 0;
    BEGIN
        SELECT NVL(SUM(c.credits), 0)
        INTO v_total_credits
        FROM enrollments e
        JOIN courses c
          ON c.course_id = e.course_id
        WHERE e.student_id = p_student_id
          AND e.status = reg_constants_pkg.c_enrollment_active;

        RETURN tuition_for_credits(v_total_credits);
    END tuition_for_student;


    -- --------------------------------------------------------
    -- Procedure: student_transcript
    -- Purpose: Display a student's enrollment transcript,
    --          GPA, total credits, and tuition.
    -- Parameters: p_student_id - student identifier.
    -- Rules: R10.
    -- --------------------------------------------------------
    PROCEDURE student_transcript(
        p_student_id IN NUMBER
    )
    IS
        v_student_name VARCHAR2(200);
        v_gpa students.gpa%TYPE;
        v_total_credits NUMBER := 0;
        v_tuition NUMBER := 0;
        v_found NUMBER := 0;

    BEGIN
        SELECT first_name || ' ' || last_name, gpa
        INTO v_student_name, v_gpa
        FROM students
        WHERE student_id = p_student_id;

        DBMS_OUTPUT.PUT_LINE('========================================');
        DBMS_OUTPUT.PUT_LINE('STUDENT TRANSCRIPT');
        DBMS_OUTPUT.PUT_LINE('========================================');
        DBMS_OUTPUT.PUT_LINE('Student ID: ' || p_student_id);
        DBMS_OUTPUT.PUT_LINE('Student Name: ' || v_student_name);
        DBMS_OUTPUT.PUT_LINE('----------------------------------------');

        FOR r_enrollment IN (
            SELECT c.course_code,
                   c.course_name,
                   c.credits,
                   e.score,
                   e.grade
            FROM enrollments e
            JOIN courses c
              ON c.course_id = e.course_id
            WHERE e.student_id = p_student_id
            ORDER BY c.course_code
        )
        LOOP
            v_found := v_found + 1;
            v_total_credits := v_total_credits + r_enrollment.credits;

            DBMS_OUTPUT.PUT_LINE(
                'Course: ' || r_enrollment.course_code ||
                ' | Name: ' || r_enrollment.course_name ||
                ' | Credits: ' || r_enrollment.credits ||
                ' | Score: ' ||
                CASE
                    WHEN r_enrollment.score IS NULL THEN 'Not graded'
                    ELSE TO_CHAR(r_enrollment.score)
                END ||
                ' | Grade: ' ||
                NVL(r_enrollment.grade, 'Not graded')
            );
        END LOOP;

        IF v_found = 0 THEN
            DBMS_OUTPUT.PUT_LINE('No enrollments found.');
        END IF;

        v_tuition := tuition_for_student(p_student_id);

        DBMS_OUTPUT.PUT_LINE('----------------------------------------');
        DBMS_OUTPUT.PUT_LINE(
            'GPA: ' || NVL(TO_CHAR(v_gpa), 'Not available')
        );
        DBMS_OUTPUT.PUT_LINE(
            'Total Credits: ' || v_total_credits
        );
        DBMS_OUTPUT.PUT_LINE(
            'Tuition: ' || reg_util_pkg.format_rwf(v_tuition)
        );
        DBMS_OUTPUT.PUT_LINE('========================================');

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            DBMS_OUTPUT.PUT_LINE(
                'Student ' || p_student_id || ' not found.'
            );
    END student_transcript;


    -- --------------------------------------------------------
    -- Procedure: course_report
    -- Purpose: Display course enrollment and grade distribution
    --          for a department or all departments.
    -- Parameters: p_department - optional department name.
    -- Rules: Uses reg_util_pkg.seats_left and letter_grade.
    -- --------------------------------------------------------
    PROCEDURE course_report(
        p_department IN VARCHAR2 DEFAULT NULL
    )
    IS
        -- Explicit outer cursor over courses.
        CURSOR c_courses IS
            SELECT course_id,
                   course_code,
                   course_name,
                   department,
                   credits,
                   max_students
            FROM courses
            WHERE p_department IS NULL
               OR UPPER(department) = UPPER(p_department)
            ORDER BY course_code;

        -- Parameterized inner cursor over each course's enrollments.
        CURSOR c_course_enrollments(
            p_course_id NUMBER
        ) IS
            SELECT score
            FROM enrollments
            WHERE course_id = p_course_id;

        v_course c_courses%ROWTYPE;

        v_a_count NUMBER;
        v_b_count NUMBER;
        v_c_count NUMBER;
        v_d_count NUMBER;
        v_f_count NUMBER;
        v_not_graded NUMBER;
        v_total NUMBER;
        v_seats_left NUMBER;
        v_course_count NUMBER := 0;

        v_letter_grade VARCHAR2(2);

    BEGIN
        DBMS_OUTPUT.PUT_LINE('========================================');
        DBMS_OUTPUT.PUT_LINE('COURSE REPORT');
        DBMS_OUTPUT.PUT_LINE(
            'Department: ' || NVL(p_department, 'ALL DEPARTMENTS')
        );
        DBMS_OUTPUT.PUT_LINE('========================================');

        OPEN c_courses;

        LOOP
            FETCH c_courses INTO v_course;
            EXIT WHEN c_courses%NOTFOUND;

            v_course_count := v_course_count + 1;

            v_a_count := 0;
            v_b_count := 0;
            v_c_count := 0;
            v_d_count := 0;
            v_f_count := 0;
            v_not_graded := 0;
            v_total := 0;

            v_seats_left :=
                reg_util_pkg.seats_left(v_course.course_id);

            DBMS_OUTPUT.PUT_LINE('----------------------------------------');
            DBMS_OUTPUT.PUT_LINE(
                'Course: ' || v_course.course_code ||
                ' - ' || v_course.course_name
            );
            DBMS_OUTPUT.PUT_LINE(
                'Department: ' || v_course.department
            );
            DBMS_OUTPUT.PUT_LINE(
                'Credits: ' || v_course.credits
            );
            DBMS_OUTPUT.PUT_LINE(
                'Seats Left: ' || v_seats_left
            );
            DBMS_OUTPUT.PUT_LINE('Grade Distribution:');

            -- Process enrollments for the current course.
            FOR r_enrollment IN c_course_enrollments(
                v_course.course_id
            )
            LOOP
                v_total := v_total + 1;

                v_letter_grade :=
                    reg_util_pkg.letter_grade(r_enrollment.score);

                IF v_letter_grade IS NULL THEN
                    v_not_graded := v_not_graded + 1;
                ELSE
                    CASE v_letter_grade
                        WHEN 'A' THEN v_a_count := v_a_count + 1;
                        WHEN 'B' THEN v_b_count := v_b_count + 1;
                        WHEN 'C' THEN v_c_count := v_c_count + 1;
                        WHEN 'D' THEN v_d_count := v_d_count + 1;
                        WHEN 'F' THEN v_f_count := v_f_count + 1;
                    END CASE;
                END IF;
            END LOOP;

            DBMS_OUTPUT.PUT_LINE('A: ' || v_a_count);
            DBMS_OUTPUT.PUT_LINE('B: ' || v_b_count);
            DBMS_OUTPUT.PUT_LINE('C: ' || v_c_count);
            DBMS_OUTPUT.PUT_LINE('D: ' || v_d_count);
            DBMS_OUTPUT.PUT_LINE('F: ' || v_f_count);
            DBMS_OUTPUT.PUT_LINE('Not graded: ' || v_not_graded);
            DBMS_OUTPUT.PUT_LINE('Total enrollments: ' || v_total);

        END LOOP;

        CLOSE c_courses;

        IF v_course_count = 0 THEN
            DBMS_OUTPUT.PUT_LINE('No courses found for this department.');
        END IF;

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


SET SERVEROUTPUT ON;


-- ============================================================
-- TEST 4.1A: TUITION FOR STUDENTS 1001 TO 1010
--
-- Purpose:
-- Verify tuition_for_student for ten students.
--
-- Expected:
-- Ten rows showing student name, active credits,
-- tuition amount, and formatted tuition.
--
-- Verification:
-- Compare tuition_amount with the Phase 0 tuition baseline.
-- ============================================================

SELECT
    s.student_id,
    s.first_name || ' ' || s.last_name AS student_name,

    (
        SELECT NVL(SUM(c.credits), 0)
        FROM enrollments e
        JOIN courses c
          ON c.course_id = e.course_id
        WHERE e.student_id = s.student_id
          AND e.status = 'Active'
    ) AS active_credits,

    report_pkg.tuition_for_student(s.student_id)
        AS tuition_amount,

    reg_util_pkg.format_rwf(
        report_pkg.tuition_for_student(s.student_id)
    ) AS formatted_tuition

FROM students s
WHERE s.student_id BETWEEN 1001 AND 1010
ORDER BY s.student_id;


-- ============================================================
-- TEST 4.1B: TUITION FOR A SPECIFIC NUMBER OF CREDITS
--
-- Purpose:
-- Verify tuition_for_credits independently.
--
-- Expected:
-- 10 credits * RWF 150,000 = RWF 1,500,000.
-- ============================================================

SELECT
    10 AS credits,
    report_pkg.tuition_for_credits(10) AS tuition_amount,
    reg_util_pkg.format_rwf(
        report_pkg.tuition_for_credits(10)
    ) AS formatted_tuition
FROM dual;


-- ============================================================
-- TEST 4.2: STUDENT TRANSCRIPT
--
-- Student:
-- Alice Johnson (Student ID 1001)
--
-- Purpose:
-- Verify student_transcript.
-- ============================================================

BEGIN
    report_pkg.student_transcript(1001);
END;
/


-- ============================================================
-- TEST 4.3A: COMPUTER SCIENCE COURSE REPORT
--
-- Purpose:
-- Verify course_report for Computer Science.
--
-- Expected:
-- - All Computer Science courses.
-- - Course details and seats left.
-- - Grade distribution A, B, C, D, F, and Not graded.
-- - Total enrollments per course.
-- ============================================================

BEGIN
    report_pkg.course_report('Computer Science');
END;
/


-- ============================================================
-- TEST 4.3B: COURSE REPORT FOR ALL DEPARTMENTS
--
-- Purpose:
-- Verify the default NULL department behavior.
--
-- Expected:
-- Courses from all departments are displayed.
-- ============================================================

BEGIN
    report_pkg.course_report(NULL);
END;
/


-- ============================================================
-- END OF PHASE 4: REPORT_PKG TESTING
-- ============================================================
