-- ============================================================
-- PHASE 4: REPORT_PKG – REPORTS AND TUITION
-- PHASE 4.1: TUITION FUNCTIONS
-- PHASE 4.2: STUDENT TRANSCRIPT
-- PHASE 4.3: COURSE REPORT
-- Author: NAMES:[IRADUKUNDA Pacifique] ID:[29752]
-- ============================================================

CREATE OR REPLACE PACKAGE BODY report_pkg AS

    ------------------------------------------------------------
    -- 4.1 FUNCTION: TUITION FOR CREDITS
    -- Applies the tuition rate from REG_CONSTANTS_PKG.
    ------------------------------------------------------------
    FUNCTION tuition_for_credits(
        p_credits IN NUMBER
    ) RETURN NUMBER
    IS
    BEGIN
        RETURN NVL(p_credits, 0)
               * reg_constants_pkg.c_tuition_per_credit;
    END tuition_for_credits;


    ------------------------------------------------------------
    -- 4.1 FUNCTION: TUITION FOR STUDENT
    -- Calculates tuition from Active enrollments only.
    -- Calls tuition_for_credits to calculate the amount.
    ------------------------------------------------------------
    FUNCTION tuition_for_student(
        p_student_id IN NUMBER
    ) RETURN NUMBER
    IS
        v_total_credits NUMBER := 0;
    BEGIN
        SELECT NVL(SUM(c.credits), 0)
        INTO v_total_credits
        FROM students s
        LEFT JOIN enrollments e
            ON s.student_id = e.student_id
           AND e.status = reg_constants_pkg.c_enrollment_active
        LEFT JOIN courses c
            ON e.course_id = c.course_id
        WHERE s.student_id = p_student_id;

        RETURN tuition_for_credits(v_total_credits);
    END tuition_for_student;


    ------------------------------------------------------------
    -- 4.2 PROCEDURE: STUDENT TRANSCRIPT
    -- Uses a cursor FOR loop over Active enrollments.
    ------------------------------------------------------------
    PROCEDURE student_transcript(
        p_student_id IN NUMBER
    )
    IS
        v_student_name VARCHAR2(120);
        v_gpa NUMBER(3,2);
        v_total_credits NUMBER := 0;
        v_count NUMBER := 0;
    BEGIN
        SELECT first_name || ' ' || last_name, gpa
        INTO v_student_name, v_gpa
        FROM students
        WHERE student_id = p_student_id;

        DBMS_OUTPUT.PUT_LINE('================================================');
        DBMS_OUTPUT.PUT_LINE('                STUDENT TRANSCRIPT');
        DBMS_OUTPUT.PUT_LINE('================================================');
        DBMS_OUTPUT.PUT_LINE('Student ID   : ' || p_student_id);
        DBMS_OUTPUT.PUT_LINE('Student Name : ' || v_student_name);
        DBMS_OUTPUT.PUT_LINE(
            'GPA          : ' ||
            NVL(TO_CHAR(v_gpa, 'FM990D00'), 'Not available')
        );
        DBMS_OUTPUT.PUT_LINE('------------------------------------------------');

        FOR r IN (
            SELECT
                c.course_code,
                c.course_name,
                c.credits,
                e.score,
                e.grade
            FROM enrollments e
            JOIN courses c
                ON e.course_id = c.course_id
            WHERE e.student_id = p_student_id
              AND e.status = reg_constants_pkg.c_enrollment_active
            ORDER BY c.course_code
        )
        LOOP
            v_count := v_count + 1;
            v_total_credits :=
                v_total_credits + NVL(r.credits, 0);

            DBMS_OUTPUT.PUT_LINE(
                r.course_code || ' | ' ||
                r.course_name || ' | Credits: ' ||
                r.credits || ' | Score: ' ||
                NVL(TO_CHAR(r.score), 'Not graded') ||
                ' | Grade: ' ||
                NVL(r.grade, 'Pending')
            );
        END LOOP;

        IF v_count = 0 THEN
            DBMS_OUTPUT.PUT_LINE(
                'No active course enrollments found.'
            );
        END IF;

        DBMS_OUTPUT.PUT_LINE('------------------------------------------------');
        DBMS_OUTPUT.PUT_LINE(
            'Total Credits : ' || v_total_credits
        );

        DBMS_OUTPUT.PUT_LINE(
            'Total Tuition : ' ||
            reg_util_pkg.format_rwf(
                tuition_for_credits(v_total_credits)
            )
        );

        DBMS_OUTPUT.PUT_LINE('================================================');

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            DBMS_OUTPUT.PUT_LINE(
                'Student not found: ' || p_student_id
            );
    END student_transcript;


    ------------------------------------------------------------
    -- 4.3 PROCEDURE: COURSE REPORT
    -- Explicit outer cursor: OPEN, FETCH, CLOSE.
    -- Inner parameterized cursor: enrollments per course.
    -- Uses REG_UTIL_PKG.LETTER_GRADE for grade distribution.
    ------------------------------------------------------------
    PROCEDURE course_report(
        p_department IN VARCHAR2 DEFAULT NULL
    )
    IS
        -- Outer cursor: retrieves courses.
        CURSOR c_courses IS
            SELECT
                course_id,
                course_code,
                course_name,
                department,
                max_students
            FROM courses
            WHERE p_department IS NULL
               OR UPPER(TRIM(department)) =
                  UPPER(TRIM(p_department))
            ORDER BY course_code;

        -- Inner parameterized cursor: retrieves enrollments.
        CURSOR c_enrollments(
            p_course_id NUMBER
        ) IS
            SELECT score
            FROM enrollments
            WHERE course_id = p_course_id
              AND status = reg_constants_pkg.c_enrollment_active;

        v_course_id NUMBER;
        v_course_code VARCHAR2(10);
        v_course_name VARCHAR2(100);
        v_department VARCHAR2(50);
        v_max_students NUMBER;

        v_seats_left NUMBER;

        v_a NUMBER;
        v_b NUMBER;
        v_c NUMBER;
        v_d NUMBER;
        v_f NUMBER;
        v_ungraded NUMBER;

        v_score NUMBER;
        v_letter_grade VARCHAR2(2);

    BEGIN
        DBMS_OUTPUT.PUT_LINE('================================================');
        DBMS_OUTPUT.PUT_LINE('                  COURSE REPORT');
        DBMS_OUTPUT.PUT_LINE('================================================');

        IF p_department IS NULL THEN
            DBMS_OUTPUT.PUT_LINE('Department: ALL');
        ELSE
            DBMS_OUTPUT.PUT_LINE(
                'Department: ' || p_department
            );
        END IF;

        -- Open the outer cursor.
        OPEN c_courses;

        LOOP
            -- Fetch one course.
            FETCH c_courses
            INTO v_course_id,
                 v_course_code,
                 v_course_name,
                 v_department,
                 v_max_students;

            EXIT WHEN c_courses%NOTFOUND;

            -- Calculate available seats.
            v_seats_left :=
                reg_util_pkg.seats_left(v_course_id);

            -- Reset grade counters for each course.
            v_a := 0;
            v_b := 0;
            v_c := 0;
            v_d := 0;
            v_f := 0;
            v_ungraded := 0;

            -- Open inner cursor for the current course.
            OPEN c_enrollments(v_course_id);

            LOOP
                FETCH c_enrollments INTO v_score;

                EXIT WHEN c_enrollments%NOTFOUND;

                IF v_score IS NULL THEN
                    v_ungraded := v_ungraded + 1;
                ELSE
                    -- Use the utility package to determine the grade.
                    v_letter_grade :=
                        reg_util_pkg.letter_grade(v_score);

                    CASE v_letter_grade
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

            -- Close inner cursor.
            CLOSE c_enrollments;

            -- Print current course report.
            DBMS_OUTPUT.PUT_LINE('------------------------------------------------');
            DBMS_OUTPUT.PUT_LINE(
                v_course_code || ' - ' || v_course_name
            );
            DBMS_OUTPUT.PUT_LINE(
                'Department       : ' || v_department
            );
            DBMS_OUTPUT.PUT_LINE(
                'Maximum Students : ' || v_max_students
            );
            DBMS_OUTPUT.PUT_LINE(
                'Seats Left       : ' || v_seats_left
            );
            DBMS_OUTPUT.PUT_LINE(
                'Grade A          : ' || v_a
            );
            DBMS_OUTPUT.PUT_LINE(
                'Grade B          : ' || v_b
            );
            DBMS_OUTPUT.PUT_LINE(
                'Grade C          : ' || v_c
            );
            DBMS_OUTPUT.PUT_LINE(
                'Grade D          : ' || v_d
            );
            DBMS_OUTPUT.PUT_LINE(
                'Grade F          : ' || v_f
            );
            DBMS_OUTPUT.PUT_LINE(
                'Ungraded         : ' || v_ungraded
            );

        END LOOP;

        -- Close outer cursor.
        CLOSE c_courses;

        DBMS_OUTPUT.PUT_LINE('================================================');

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


-- Tuition Calculation
SELECT student_id,
       first_name,
       last_name,
       report_pkg.tuition_for_student(student_id) AS tuition_rwf
FROM students
WHERE student_id BETWEEN 1001 AND 1010
ORDER BY student_id;

--Student transcript
SET SERVEROUTPUT ON;

BEGIN
    report_pkg.student_transcript(1001);
END;
/
--Course report
SET SERVEROUTPUT ON;

BEGIN
    report_pkg.course_report('Computer Science');
END;
/