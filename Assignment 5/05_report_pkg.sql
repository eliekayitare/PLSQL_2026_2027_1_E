```sql
-- =========================================================
-- ASSIGNMENT 5 - PHASE 4
-- REPORT_PKG: TUITION, TRANSCRIPTS AND COURSE REPORTS
-- =========================================================

-- PACKAGE SPECIFICATION
-- Purpose: Tuition calculations, student transcripts and
--          course reports.
-- Public routines:
--   tuition_for_student
--   tuition_for_credits
--   student_transcript
--   course_report
-- =========================================================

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

-- =========================================================
-- PACKAGE BODY
-- =========================================================

CREATE OR REPLACE PACKAGE BODY report_pkg AS

    -- -----------------------------------------------------
    -- FUNCTION: tuition_for_credits
    -- Purpose : Calculates tuition from the credit amount.
    -- Parameter: p_credits - number of credits.
    -- -----------------------------------------------------

    FUNCTION tuition_for_credits(
        p_credits IN NUMBER
    ) RETURN NUMBER IS
    BEGIN
        IF p_credits IS NULL OR p_credits < 0 THEN
            RETURN NULL;
        END IF;

        RETURN p_credits * reg_constants_pkg.c_tuition_per_credit;
    END tuition_for_credits;


    -- -----------------------------------------------------
    -- FUNCTION: tuition_for_student
    -- Purpose : Calculates tuition for a student.
    -- Parameter: p_student_id - student ID.
    -- Uses   : Active enrollments and tuition_for_credits.
    -- -----------------------------------------------------

    FUNCTION tuition_for_student(
        p_student_id IN NUMBER
    ) RETURN NUMBER IS

        v_total_credits NUMBER;

    BEGIN

        SELECT NVL(SUM(c.credits), 0)
        INTO v_total_credits
        FROM enrollments e
        JOIN courses c
            ON c.course_id = e.course_id
        WHERE e.student_id = p_student_id
          AND e.status = 'Active';

        RETURN tuition_for_credits(v_total_credits);

    END tuition_for_student;


    -- -----------------------------------------------------
    -- PROCEDURE: student_transcript
    -- Purpose : Displays a student's academic transcript.
    -- Parameter: p_student_id - student ID.
    -- Displays: Courses, scores, grades, GPA, credits,
    --           and formatted tuition.
    -- Technique: Cursor FOR loop.
    -- -----------------------------------------------------

    PROCEDURE student_transcript(
        p_student_id IN NUMBER
    ) IS

        v_student_name VARCHAR2(200);
        v_student_gpa students.gpa%TYPE;
        v_total_credits NUMBER := 0;
        v_tuition NUMBER;
        v_course_count NUMBER := 0;

    BEGIN

        SELECT reg_util_pkg.student_name(student_id),
               gpa
        INTO v_student_name,
             v_student_gpa
        FROM students
        WHERE student_id = p_student_id;

        DBMS_OUTPUT.PUT_LINE('========================================');
        DBMS_OUTPUT.PUT_LINE('STUDENT TRANSCRIPT');
        DBMS_OUTPUT.PUT_LINE('========================================');
        DBMS_OUTPUT.PUT_LINE('Student ID: ' || p_student_id);
        DBMS_OUTPUT.PUT_LINE('Student: ' || v_student_name);
        DBMS_OUTPUT.PUT_LINE('');
        DBMS_OUTPUT.PUT_LINE('COURSE DETAILS');
        DBMS_OUTPUT.PUT_LINE('----------------------------------------');

        FOR r IN (
            SELECT c.course_code,
                   c.course_name,
                   c.credits,
                   e.score
            FROM enrollments e
            JOIN courses c
                ON c.course_id = e.course_id
            WHERE e.student_id = p_student_id
              AND e.status = 'Active'
            ORDER BY c.course_code
        )
        LOOP

            v_course_count := v_course_count + 1;
            v_total_credits := v_total_credits + r.credits;

            DBMS_OUTPUT.PUT_LINE(
                r.course_code || ' | '
                || r.course_name || ' | Credits: '
                || r.credits || ' | Score: '
                || NVL(TO_CHAR(r.score), 'Not graded')
                || ' | Grade: '
                || NVL(reg_util_pkg.letter_grade(r.score), 'N/A')
            );

        END LOOP;

        IF v_course_count = 0 THEN
            DBMS_OUTPUT.PUT_LINE('No active enrollments found.');
        END IF;

        v_tuition := tuition_for_student(p_student_id);

        DBMS_OUTPUT.PUT_LINE('');
        DBMS_OUTPUT.PUT_LINE('----------------------------------------');
        DBMS_OUTPUT.PUT_LINE('GPA: ' || NVL(TO_CHAR(v_student_gpa), 'N/A'));
        DBMS_OUTPUT.PUT_LINE('Total credits: ' || v_total_credits);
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


    -- -----------------------------------------------------
    -- PROCEDURE: course_report
    -- Purpose : Displays course enrollment and grade reports.
    -- Parameter: p_department - department or NULL for all.
    -- Technique: Explicit outer cursor and parameterized
    --            inner cursor.
    -- Displays: Department, seats left, enrollment totals
    --           and grade distribution.
    -- -----------------------------------------------------

    PROCEDURE course_report(
        p_department IN VARCHAR2 DEFAULT NULL
    ) IS

        CURSOR c_courses IS
            SELECT course_id,
                   course_code,
                   course_name,
                   department,
                   max_students
            FROM courses
            WHERE p_department IS NULL
               OR UPPER(department) = UPPER(p_department)
            ORDER BY department, course_code;

        CURSOR c_enrollments(p_course_id NUMBER) IS
            SELECT score
            FROM enrollments
            WHERE course_id = p_course_id
              AND status = 'Active';

        v_course c_courses%ROWTYPE;

        v_total NUMBER;
        v_grade_a NUMBER;
        v_grade_b NUMBER;
        v_grade_c NUMBER;
        v_grade_d NUMBER;
        v_grade_f NUMBER;
        v_ungraded NUMBER;
        v_score NUMBER;
        v_course_count NUMBER := 0;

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

            v_total := 0;
            v_grade_a := 0;
            v_grade_b := 0;
            v_grade_c := 0;
            v_grade_d := 0;
            v_grade_f := 0;
            v_ungraded := 0;

            DBMS_OUTPUT.PUT_LINE('');
            DBMS_OUTPUT.PUT_LINE(
                v_course.course_code || ' - '
                || v_course.course_name
            );

            DBMS_OUTPUT.PUT_LINE(
                'Department: ' || v_course.department
            );

            DBMS_OUTPUT.PUT_LINE(
                'Seats left: '
                || NVL(
                    TO_CHAR(reg_util_pkg.seats_left(v_course.course_id)),
                    'N/A'
                )
            );

            OPEN c_enrollments(v_course.course_id);

            LOOP

                FETCH c_enrollments INTO v_score;
                EXIT WHEN c_enrollments%NOTFOUND;

                v_total := v_total + 1;

                IF v_score IS NULL THEN

                    v_ungraded := v_ungraded + 1;

                ELSE

                    CASE reg_util_pkg.letter_grade(v_score)
                        WHEN 'A' THEN v_grade_a := v_grade_a + 1;
                        WHEN 'B' THEN v_grade_b := v_grade_b + 1;
                        WHEN 'C' THEN v_grade_c := v_grade_c + 1;
                        WHEN 'D' THEN v_grade_d := v_grade_d + 1;
                        WHEN 'F' THEN v_grade_f := v_grade_f + 1;
                    END CASE;

                END IF;

            END LOOP;

            CLOSE c_enrollments;

            DBMS_OUTPUT.PUT_LINE(
                'Active enrollments: ' || v_total
            );

            DBMS_OUTPUT.PUT_LINE(
                'A: ' || v_grade_a
                || ' | B: ' || v_grade_b
                || ' | C: ' || v_grade_c
                || ' | D: ' || v_grade_d
                || ' | F: ' || v_grade_f
                || ' | Not graded: ' || v_ungraded
            );

        END LOOP;

        CLOSE c_courses;

        IF v_course_count = 0 THEN
            DBMS_OUTPUT.PUT_LINE('No courses found.');
        END IF;

        DBMS_OUTPUT.PUT_LINE('');
        DBMS_OUTPUT.PUT_LINE('COURSE REPORT COMPLETED.');
        DBMS_OUTPUT.PUT_LINE('========================================');

    END course_report;

END report_pkg;
/

-- =========================================================
-- PHASE 4 TESTS
-- =========================================================

-- TEST 1: TUITION BASELINE COMPARISON
-- Students 1001 to 1010

SELECT
    s.student_id,
    s.first_name || ' ' || s.last_name AS student_name,
    COUNT(e.enrollment_id) AS active_enrollments,
    NVL(SUM(c.credits), 0) AS total_credits,
    NVL(SUM(c.credits), 0) * 150000 AS baseline_tuition,
    report_pkg.tuition_for_student(s.student_id) AS package_tuition,
    CASE
        WHEN NVL(SUM(c.credits), 0) * 150000
             = report_pkg.tuition_for_student(s.student_id)
        THEN 'MATCH'
        ELSE 'MISMATCH'
    END AS result
FROM students s
LEFT JOIN enrollments e
    ON e.student_id = s.student_id
   AND e.status = 'Active'
LEFT JOIN courses c
    ON c.course_id = e.course_id
WHERE s.student_id BETWEEN 1001 AND 1010
GROUP BY
    s.student_id,
    s.first_name,
    s.last_name
ORDER BY s.student_id;


-- TEST 2: TUITION FOR 3 CREDITS

SELECT report_pkg.tuition_for_credits(3) AS tuition
FROM dual;


-- TEST 3: TUITION FOR 10 CREDITS

SELECT report_pkg.tuition_for_credits(10) AS tuition
FROM dual;


-- TEST 4: STUDENT TRANSCRIPT

BEGIN
    report_pkg.student_transcript(1001);
END;
/


-- TEST 5: COMPUTER SCIENCE COURSE REPORT

BEGIN
    report_pkg.course_report('Computer Science');
END;
/


-- TEST 6: ALL DEPARTMENTS COURSE REPORT

BEGIN
    report_pkg.course_report;
END;
/


-- =========================================================
-- FINAL VERIFICATION
-- =========================================================

-- Package status

SELECT object_name,
       object_type,
       status
FROM user_objects
WHERE object_name = 'REPORT_PKG'
ORDER BY object_type;


-- Compilation errors

SELECT line,
       position,
       text
FROM user_errors
WHERE name = 'REPORT_PKG'
ORDER BY sequence;


-- Package source

SELECT name,
       type,
       line,
       text
FROM user_source
WHERE name = 'REPORT_PKG'
ORDER BY type, line;
```