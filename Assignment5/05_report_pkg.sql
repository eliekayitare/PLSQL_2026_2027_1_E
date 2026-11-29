-- ===========================================
-- PACKAGE : report_pkg
-- Purpose : Provides tuition calculations and
--           Registrar reporting functions.
-- Public  : tuition_for_student,
--           tuition_for_credits,
--           student_transcript,
--           course_report.
-- Name  : Nelia Pius Okumu
-- ID      : 28215
-- ===========================================

CREATE OR REPLACE PACKAGE report_pkg AS

  FUNCTION  tuition_for_student(p_student_id NUMBER) RETURN NUMBER;

  FUNCTION  tuition_for_credits(p_credits NUMBER) RETURN NUMBER;
  
  PROCEDURE student_transcript(p_student_id IN NUMBER);
  
  PROCEDURE course_report(p_department IN VARCHAR2 DEFAULT NULL);
  
END report_pkg;
/
SHOW ERRORS

-- ===========================================
-- PACKAGE BODY : report_pkg
-- Purpose      : Implements tuition calculations
--                and Registrar reports.
-- ===========================================

CREATE OR REPLACE PACKAGE BODY report_pkg AS


    -- =========================================
    -- FUNCTION : tuition_for_credits
    -- Purpose  : Calculates tuition from credits
    --            using the centralized tuition rate.
    -- =========================================
    FUNCTION tuition_for_credits(
        p_credits NUMBER
    ) RETURN NUMBER
    IS
    BEGIN
        RETURN NVL(p_credits, 0) *
               reg_constants_pkg.c_tuition_per_credit;
    END tuition_for_credits;


    -- =========================================
    -- FUNCTION : tuition_for_student
    -- Purpose  : Calculates tuition for a student
    --            using only Active enrollments.
    -- =========================================
    FUNCTION tuition_for_student(
        p_student_id NUMBER
    ) RETURN NUMBER
    IS
        v_credits NUMBER;
    BEGIN

        SELECT NVL(SUM(c.credits), 0)
        INTO v_credits
        FROM enrollments e
        JOIN courses c
            ON c.course_id = e.course_id
        WHERE e.student_id = p_student_id
          AND e.status =
              reg_constants_pkg.c_status_active;

        -- Use the credits function instead of
        -- repeating the tuition calculation.
        RETURN tuition_for_credits(v_credits);

    END tuition_for_student;


    -- =========================================
    -- PROCEDURE : student_transcript
    -- Purpose   : Displays all enrollments,
    --             grades, GPA, credits and tuition
    --             for a student.
    -- =========================================
    PROCEDURE student_transcript(
        p_student_id IN NUMBER
    )
    IS
        v_student_name VARCHAR2(200);
        v_gpa          students.gpa%TYPE;
        v_total_credits NUMBER := 0;
        v_tuition       NUMBER := 0;

        CURSOR c_transcript IS
            SELECT c.course_code,
                   c.course_name,
                   c.credits,
                   e.score,
                   e.grade,
                   e.status
            FROM enrollments e
            JOIN courses c
                ON c.course_id = e.course_id
            WHERE e.student_id = p_student_id
            ORDER BY c.course_code;

    BEGIN

        v_student_name :=
            reg_util_pkg.student_name(p_student_id);


        BEGIN
            SELECT gpa
            INTO v_gpa
            FROM students
            WHERE student_id = p_student_id;

        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                DBMS_OUTPUT.PUT_LINE(
                    'Student not found.'
                );
                RETURN;
        END;


        DBMS_OUTPUT.PUT_LINE(
            '=========================================='
        );

        DBMS_OUTPUT.PUT_LINE(
            'Student: ' || v_student_name
        );

        DBMS_OUTPUT.PUT_LINE(
            '=========================================='
        );


        FOR r IN c_transcript LOOP

            DBMS_OUTPUT.PUT_LINE(
                r.course_code || ' - ' ||
                r.course_name ||
                ' | Credits: ' ||
                r.credits ||
                ' | Score: ' ||
                CASE
                    WHEN r.score IS NULL
                    THEN 'Not graded'
                    ELSE TO_CHAR(r.score)
                END ||
                ' | Grade: ' ||
                NVL(r.grade, 'Not graded')
            );

        END LOOP;


        -- Total active credits.
        SELECT NVL(SUM(c.credits), 0)
        INTO v_total_credits
        FROM enrollments e
        JOIN courses c
            ON c.course_id = e.course_id
        WHERE e.student_id = p_student_id
          AND e.status =
              reg_constants_pkg.c_status_active;


        v_tuition :=
            tuition_for_student(p_student_id);


        DBMS_OUTPUT.PUT_LINE(
            '------------------------------------------'
        );

        DBMS_OUTPUT.PUT_LINE(
            'GPA: ' || NVL(TO_CHAR(v_gpa), 'Not calculated')
        );

        DBMS_OUTPUT.PUT_LINE(
            'Total Active Credits: ' ||
            v_total_credits
        );

        DBMS_OUTPUT.PUT_LINE(
            'Tuition: ' ||
            reg_util_pkg.format_rwf(v_tuition)
        );

        DBMS_OUTPUT.PUT_LINE(
            '=========================================='
        );

    END student_transcript;


    -- =========================================
    -- PROCEDURE : course_report
    -- Purpose   : Displays course information,
    --             seats remaining and grade
    --             distribution.
    -- =========================================
        PROCEDURE course_report(
        p_department IN VARCHAR2 DEFAULT NULL
    )
    IS
        v_course_id     courses.course_id%TYPE;
        v_course_code   courses.course_code%TYPE;
        v_course_name   courses.course_name%TYPE;
        v_credits       courses.credits%TYPE;
        v_department    courses.department%TYPE;
        v_score         enrollments.score%TYPE;

        v_a NUMBER;
        v_b NUMBER;
        v_c NUMBER;
        v_d NUMBER;
        v_f NUMBER;
        v_ungraded NUMBER;

        CURSOR c_courses IS
            SELECT course_id,
                   course_code,
                   course_name,
                   credits,
                   department
            FROM courses
            WHERE p_department IS NULL
               OR UPPER(department) = UPPER(p_department)
            ORDER BY course_id;

        CURSOR c_enrollments(
            p_course_id NUMBER
        ) IS
            SELECT score
            FROM enrollments
            WHERE course_id = p_course_id;

    BEGIN
    
        OPEN c_courses;

        LOOP

            FETCH c_courses INTO
                v_course_id,
                v_course_code,
                v_course_name,
                v_credits,
                v_department;

            EXIT WHEN c_courses%NOTFOUND;

            v_a := 0;
            v_b := 0;
            v_c := 0;
            v_d := 0;
            v_f := 0;
            v_ungraded := 0;


            OPEN c_enrollments(v_course_id);

            LOOP

                FETCH c_enrollments INTO v_score;

                EXIT WHEN c_enrollments%NOTFOUND;


                IF v_score IS NULL THEN

                    v_ungraded :=
                        v_ungraded + 1;

                ELSE

                    CASE reg_util_pkg.letter_grade(v_score)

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


            DBMS_OUTPUT.PUT_LINE(
                '------------------------------------------'
            );

            DBMS_OUTPUT.PUT_LINE(
                v_course_code || ' - ' ||
                v_course_name ||
                ' | Credits: ' ||
                v_credits
            );

            DBMS_OUTPUT.PUT_LINE(
                'Seats left: ' ||
                reg_util_pkg.seats_left(v_course_id)
            );

            DBMS_OUTPUT.PUT_LINE(
                'A: ' || v_a ||
                '  B: ' || v_b ||
                '  C: ' || v_c ||
                '  D: ' || v_d ||
                '  F: ' || v_f
            );

            DBMS_OUTPUT.PUT_LINE(
                'Ungraded: ' || v_ungraded
            );

        END LOOP;

        CLOSE c_courses;

    END course_report;


END report_pkg;
/

--Compilation
SELECT object_name, object_type, status
FROM user_objects
WHERE object_name = 'REPORT_PKG';