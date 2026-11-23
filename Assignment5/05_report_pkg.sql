
-- ===========================================
-- ASSIGNMENT 5: PHASE 4
-- Package: report_pkg
-- Purpose: Tuition functions and student/course reports
-- Manzi Kevin | ID: 28242
-- ===========================================

SET SERVEROUTPUT ON;

-- 4.1 PACKAGE SPECIFICATION

CREATE OR REPLACE PACKAGE report_pkg AS

    FUNCTION tuition_for_student(
        p_student_id IN NUMBER
    ) RETURN NUMBER;

    FUNCTION tuition_for_credits(
        p_credits IN NUMBER
    ) RETURN NUMBER;

    PROCEDURE student_transcript(
        p_student_id IN NUMBER
    );

    PROCEDURE course_report(
        p_department IN VARCHAR2 DEFAULT NULL
    );

END report_pkg;
/

-- PACKAGE BODY

CREATE OR REPLACE PACKAGE BODY report_pkg AS

    -- CURSOR: c_courses
    -- Purpose: Retrieves courses by department.

    CURSOR c_courses(
        p_department IN VARCHAR2
    )
    IS
        SELECT course_id,
               course_code,
               course_name,
               department
        FROM courses
        WHERE p_department IS NULL
           OR UPPER(department) = UPPER(p_department)
        ORDER BY course_code;

    -- CURSOR: c_enrollments
    -- Purpose: Retrieves enrollment scores for one course.

    CURSOR c_enrollments(
        p_course_id IN NUMBER
    )
    IS
        SELECT score
        FROM enrollments
        WHERE course_id = p_course_id;

    -- FUNCTION: tuition_for_credits
    -- Purpose: Calculates tuition based on credits.
    -- Rule: R10

    FUNCTION tuition_for_credits(
        p_credits IN NUMBER
    ) RETURN NUMBER
    IS
    BEGIN
        IF p_credits IS NULL THEN
            RETURN 0;
        END IF;

        RETURN p_credits * reg_constants_pkg.c_tuition_rate;

    END tuition_for_credits;

    -- FUNCTION: tuition_for_student
    -- Purpose: Calculates tuition for one student.
    -- Rule: R10 - Only Active enrollments are counted.
    -- Uses tuition_for_credits.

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

    -- PROCEDURE: student_transcript
    -- Purpose: Displays a student's academic transcript.
    -- Uses a cursor FOR loop.

    PROCEDURE student_transcript(
        p_student_id IN NUMBER
    )
    IS
        v_student_name  VARCHAR2(200);
        v_gpa           NUMBER;
        v_total_credits NUMBER := 0;
        v_tuition       NUMBER;

    BEGIN

        SELECT reg_util_pkg.student_name(s.student_id),
               s.gpa
        INTO v_student_name,
             v_gpa
        FROM students s
        WHERE s.student_id = p_student_id;

        DBMS_OUTPUT.PUT_LINE('======================================');
        DBMS_OUTPUT.PUT_LINE('           STUDENT TRANSCRIPT');
        DBMS_OUTPUT.PUT_LINE('======================================');

        DBMS_OUTPUT.PUT_LINE('Student: ' || v_student_name);
        DBMS_OUTPUT.PUT_LINE('Student ID: ' || p_student_id);

        DBMS_OUTPUT.PUT_LINE('--------------------------------------');

        DBMS_OUTPUT.PUT_LINE(
            'COURSE | NAME | CREDITS | SCORE | GRADE'
        );

        DBMS_OUTPUT.PUT_LINE('--------------------------------------');

        -- Cursor FOR loop over student's enrollments

        FOR r IN (
            SELECT c.course_code,
                   c.course_name,
                   c.credits,
                   e.score
            FROM enrollments e
            JOIN courses c
                ON e.course_id = c.course_id
            WHERE e.student_id = p_student_id
            ORDER BY c.course_code
        )
        LOOP

            v_total_credits := v_total_credits + NVL(r.credits, 0);

            DBMS_OUTPUT.PUT_LINE(
                r.course_code || ' | ' ||
                r.course_name || ' | ' ||
                r.credits || ' | ' ||

                CASE
                    WHEN r.score IS NULL THEN 'Not graded'
                    ELSE TO_CHAR(r.score)
                END || ' | ' ||

                CASE
                    WHEN r.score IS NULL THEN 'Not graded'
                    ELSE reg_util_pkg.letter_grade(r.score)
                END
            );

        END LOOP;

        -- Calculate tuition

        v_tuition := tuition_for_student(p_student_id);

        DBMS_OUTPUT.PUT_LINE('--------------------------------------');

        DBMS_OUTPUT.PUT_LINE(
            'GPA: ' || NVL(TO_CHAR(v_gpa), 'N/A')
        );

        DBMS_OUTPUT.PUT_LINE(
            'Total Credits: ' || v_total_credits
        );

        DBMS_OUTPUT.PUT_LINE(
            'Tuition: ' || reg_util_pkg.format_rwf(v_tuition)
        );

        DBMS_OUTPUT.PUT_LINE('======================================');

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            DBMS_OUTPUT.PUT_LINE(
                'Student not found: ' || p_student_id
            );

    END student_transcript;

    -- PROCEDURE: course_report
    -- Purpose: Displays course seats and grade distribution.
    -- Uses explicit outer and parameterized inner cursors.

    PROCEDURE course_report(
        p_department IN VARCHAR2 DEFAULT NULL
    )
    IS

        r_course c_courses%ROWTYPE;

        v_score NUMBER;
        v_grade VARCHAR2(2);

        v_a NUMBER := 0;
        v_b NUMBER := 0;
        v_c NUMBER := 0;
        v_d NUMBER := 0;
        v_f NUMBER := 0;
        v_ungraded NUMBER := 0;

        v_seats NUMBER;
        v_course_count NUMBER := 0;

    BEGIN

        DBMS_OUTPUT.PUT_LINE('======================================');

        DBMS_OUTPUT.PUT_LINE('              COURSE REPORT');

        DBMS_OUTPUT.PUT_LINE(
            'Department: ' ||
            NVL(p_department, 'All Departments')
        );

        DBMS_OUTPUT.PUT_LINE('======================================');

        -- Explicit outer cursor

        OPEN c_courses(p_department);

        LOOP

            FETCH c_courses INTO r_course;

            EXIT WHEN c_courses%NOTFOUND;

            v_course_count := v_course_count + 1;

            -- Reset grade counters for each course

            v_a := 0;
            v_b := 0;
            v_c := 0;
            v_d := 0;
            v_f := 0;
            v_ungraded := 0;

            -- Calculate available seats

            v_seats :=
                reg_util_pkg.seats_left(r_course.course_id);

            DBMS_OUTPUT.PUT_LINE('--------------------------------------');

            DBMS_OUTPUT.PUT_LINE(
                'Course: ' || r_course.course_code
            );

            DBMS_OUTPUT.PUT_LINE(
                'Name: ' || r_course.course_name
            );

            DBMS_OUTPUT.PUT_LINE(
                'Department: ' || r_course.department
            );

            DBMS_OUTPUT.PUT_LINE(
                'Seats Left: ' ||
                NVL(TO_CHAR(v_seats), 'N/A')
            );

            -- Open parameterized inner cursor

            OPEN c_enrollments(r_course.course_id);

            LOOP

                FETCH c_enrollments INTO v_score;

                EXIT WHEN c_enrollments%NOTFOUND;

                IF v_score IS NULL THEN

                    v_ungraded := v_ungraded + 1;

                ELSE

                    v_grade :=
                        reg_util_pkg.letter_grade(v_score);

                    CASE v_grade
                        WHEN 'A' THEN
                            v_a := v_a + 1;

                        WHEN 'B' THEN
                            v_b := v_b + 1;

                        WHEN 'C' THEN
                            v_c := v_c + 1;

                        WHEN 'D' THEN
                            v_d := v_d + 1;

                        WHEN 'F' THEN
                            v_f := v_f + 1;
                    END CASE;

                END IF;

            END LOOP;

            CLOSE c_enrollments;

            -- Display grade distribution

            DBMS_OUTPUT.PUT_LINE('Grade Distribution:');

            DBMS_OUTPUT.PUT_LINE('A: ' || v_a);
            DBMS_OUTPUT.PUT_LINE('B: ' || v_b);
            DBMS_OUTPUT.PUT_LINE('C: ' || v_c);
            DBMS_OUTPUT.PUT_LINE('D: ' || v_d);
            DBMS_OUTPUT.PUT_LINE('F: ' || v_f);
            DBMS_OUTPUT.PUT_LINE('Ungraded: ' || v_ungraded);

        END LOOP;

        -- Close explicit outer cursor

        CLOSE c_courses;

        IF v_course_count = 0 THEN
            DBMS_OUTPUT.PUT_LINE('No courses found.');
        END IF;

        DBMS_OUTPUT.PUT_LINE('======================================');

    EXCEPTION
        WHEN OTHERS THEN

            IF c_enrollments%ISOPEN THEN
                CLOSE c_enrollments;
            END IF;

            IF c_courses%ISOPEN THEN
                CLOSE c_courses;
            END IF;

            RAISE;

    END course_report;

END report_pkg;
/

-- TESTING AND VERIFICATION

-- Check package compilation status

SELECT
    object_name,
    object_type,
    status
FROM user_objects
WHERE object_name = 'REPORT_PKG'
ORDER BY object_type;

-- Check compilation errors

SELECT
    line,
    position,
    text
FROM user_errors
WHERE name = 'REPORT_PKG'
ORDER BY sequence;

-- TEST 4.1: Tuition for students 1001 to 1010
-- Compare with Phase 0 baseline

SELECT
    s.student_id,
    s.first_name || ' ' || s.last_name AS student_name,
    NVL(b.total_credits, 0) AS active_credits,

    NVL(b.total_credits, 0) *
        reg_constants_pkg.c_tuition_rate
        AS phase_0_baseline_tuition,

    report_pkg.tuition_for_student(s.student_id)
        AS package_tuition,

    report_pkg.tuition_for_student(s.student_id)
        - (
            NVL(b.total_credits, 0) *
            reg_constants_pkg.c_tuition_rate
          ) AS difference

FROM students s

LEFT JOIN (
    SELECT
        e.student_id,
        SUM(c.credits) AS total_credits
    FROM enrollments e
    JOIN courses c
        ON e.course_id = c.course_id
    WHERE e.status = reg_constants_pkg.c_enrollment_active
    GROUP BY e.student_id
) b
    ON b.student_id = s.student_id

WHERE s.student_id BETWEEN 1001 AND 1010

ORDER BY s.student_id;

-- Test tuition_for_credits directly

SELECT
    12 AS credits,
    report_pkg.tuition_for_credits(12) AS tuition
FROM dual;

-- TEST 4.2: Student transcript

BEGIN
    report_pkg.student_transcript(1001);
END;
/

-- TEST 4.3: Computer Science course report

BEGIN
    report_pkg.course_report('Computer Science');
END;
/

-- TEST: All departments

BEGIN
    report_pkg.course_report;
END;
/
