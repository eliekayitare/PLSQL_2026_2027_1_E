
SET SERVEROUTPUT ON;

-- ==========================================
-- PACKAGE SPECIFICATION
-- ==========================================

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

-- ==========================================
-- PACKAGE BODY
-- ==========================================

CREATE OR REPLACE PACKAGE BODY report_pkg AS

    -- Calculate tuition for a given number of credits
    FUNCTION tuition_for_credits(
        p_credits IN NUMBER
    ) RETURN NUMBER
    IS
    BEGIN
        RETURN p_credits * reg_constants_pkg.c_tuition_per_credit;
    END tuition_for_credits;


    -- Calculate tuition for a student's active enrollments
    FUNCTION tuition_for_student(
        p_student_id IN NUMBER
    ) RETURN NUMBER
    IS
        v_total_credits NUMBER;
    BEGIN
        SELECT NVL(SUM(c.credits), 0)
        INTO v_total_credits
        FROM enrollments e
        JOIN courses c ON e.course_id = c.course_id
        WHERE e.student_id = p_student_id
          AND e.status = reg_constants_pkg.c_enrollment_status_active;

        RETURN tuition_for_credits(v_total_credits);
    END tuition_for_student;


    -- Display a student's transcript
    PROCEDURE student_transcript(
        p_student_id IN NUMBER
    )
    IS
        v_student_name VARCHAR2(100);
        v_gpa NUMBER;
        v_total_credits NUMBER;
        v_tuition NUMBER;
    BEGIN
        v_student_name := reg_util_pkg.student_name(p_student_id);

        IF v_student_name IS NULL THEN
            DBMS_OUTPUT.PUT_LINE('Student not found.');
            RETURN;
        END IF;

        DBMS_OUTPUT.PUT_LINE('STUDENT TRANSCRIPT');
        DBMS_OUTPUT.PUT_LINE('Student: ' || v_student_name);
        DBMS_OUTPUT.PUT_LINE('--------------------------------');

        FOR r IN (
            SELECT c.course_code,
                   c.course_name,
                   c.credits,
                   e.score,
                   e.grade
            FROM enrollments e
            JOIN courses c ON e.course_id = c.course_id
            WHERE e.student_id = p_student_id
            ORDER BY c.course_code
        )
        LOOP
            DBMS_OUTPUT.PUT_LINE(
                r.course_code || ' - ' ||
                r.course_name || ' | Credits: ' ||
                r.credits || ' | Score: ' ||
                NVL(TO_CHAR(r.score), 'Not graded') ||
                ' | Grade: ' ||
                NVL(r.grade, 'Not graded')
            );
        END LOOP;

        SELECT gpa
        INTO v_gpa
        FROM students
        WHERE student_id = p_student_id;

        SELECT NVL(SUM(c.credits), 0)
        INTO v_total_credits
        FROM enrollments e
        JOIN courses c ON e.course_id = c.course_id
        WHERE e.student_id = p_student_id
          AND e.status = reg_constants_pkg.c_enrollment_status_active;

        v_tuition := tuition_for_student(p_student_id);

        DBMS_OUTPUT.PUT_LINE('--------------------------------');
        DBMS_OUTPUT.PUT_LINE(
            'GPA: ' || NVL(TO_CHAR(v_gpa), 'Not available')
        );
        DBMS_OUTPUT.PUT_LINE('Total Credits: ' || v_total_credits);
        DBMS_OUTPUT.PUT_LINE(
            'Tuition: ' || reg_util_pkg.format_rwf(v_tuition)
        );

    END student_transcript;


    -- Display course information and grade distribution
    PROCEDURE course_report(
        p_department IN VARCHAR2 DEFAULT NULL
    )
    IS
        -- Outer cursor: gets courses
        CURSOR c_courses IS
            SELECT course_id,
                   course_code,
                   course_name
            FROM courses
            WHERE p_department IS NULL
               OR department = p_department
            ORDER BY course_code;

        -- Inner parameterized cursor: gets scores for one course
        CURSOR c_grades(p_course_id NUMBER) IS
            SELECT score
            FROM enrollments
            WHERE course_id = p_course_id;

        v_course_id NUMBER;
        v_course_code VARCHAR2(30);
        v_course_name VARCHAR2(100);

        v_grade_a NUMBER;
        v_grade_b NUMBER;
        v_grade_c NUMBER;
        v_grade_d NUMBER;
        v_grade_f NUMBER;
        v_ungraded NUMBER;

    BEGIN
        OPEN c_courses;

        LOOP
            FETCH c_courses
            INTO v_course_id, v_course_code, v_course_name;

            EXIT WHEN c_courses%NOTFOUND;

            -- Reset counts for each course
            v_grade_a := 0;
            v_grade_b := 0;
            v_grade_c := 0;
            v_grade_d := 0;
            v_grade_f := 0;
            v_ungraded := 0;

            DBMS_OUTPUT.PUT_LINE('--------------------------------');
            DBMS_OUTPUT.PUT_LINE(
                v_course_code || ' - ' || v_course_name
            );

            DBMS_OUTPUT.PUT_LINE(
                'Seats left: ' ||
                reg_util_pkg.seats_left(v_course_id)
            );

            -- Read and count each enrollment's score
            FOR r IN c_grades(v_course_id)
            LOOP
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

            DBMS_OUTPUT.PUT_LINE(
                'Grades: A=' || v_grade_a ||
                ', B=' || v_grade_b ||
                ', C=' || v_grade_c ||
                ', D=' || v_grade_d ||
                ', F=' || v_grade_f ||
                ', Ungraded=' || v_ungraded
            );

        END LOOP;

        CLOSE c_courses;

    EXCEPTION
        WHEN OTHERS THEN
            IF c_courses%ISOPEN THEN
                CLOSE c_courses;
            END IF;
            RAISE;

    END course_report;

END report_pkg;
/
