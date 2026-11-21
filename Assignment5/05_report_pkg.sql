SET SERVEROUTPUT ON;


CREATE OR REPLACE PACKAGE report_pkg IS

    FUNCTION tuition_for_student(
        p_student_id NUMBER
    ) RETURN NUMBER;

    FUNCTION tuition_for_credits(
        p_credits NUMBER
    ) RETURN NUMBER;

    PROCEDURE student_transcript(
        p_student_id NUMBER
    );

    PROCEDURE course_report(
        p_department VARCHAR2 DEFAULT NULL
    );

END report_pkg;
/


CREATE OR REPLACE PACKAGE BODY report_pkg IS

    FUNCTION tuition_for_credits(
        p_credits NUMBER
    ) RETURN NUMBER
    IS
    BEGIN
        RETURN NVL(p_credits, 0) *
               reg_constants_pkg.c_tuition_rate;
    END tuition_for_credits;


    FUNCTION tuition_for_student(
        p_student_id NUMBER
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
          AND UPPER(e.status) = 'ACTIVE';

        RETURN tuition_for_credits(v_total_credits);
    END tuition_for_student;


    PROCEDURE student_transcript(
        p_student_id NUMBER
    )
    IS
        v_student_name VARCHAR2(200);
        v_gpa NUMBER;
        v_total_credits NUMBER := 0;
        v_tuition NUMBER := 0;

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
            ORDER BY e.enrollment_date, c.course_code;

    BEGIN
        SELECT first_name || ' ' || last_name,
               gpa
        INTO v_student_name, v_gpa
        FROM students
        WHERE student_id = p_student_id;

        DBMS_OUTPUT.PUT_LINE('====================================');
        DBMS_OUTPUT.PUT_LINE('STUDENT TRANSCRIPT');
        DBMS_OUTPUT.PUT_LINE('====================================');
        DBMS_OUTPUT.PUT_LINE('Student ID: ' || p_student_id);
        DBMS_OUTPUT.PUT_LINE('Student Name: ' || v_student_name);
        DBMS_OUTPUT.PUT_LINE(
            'GPA: ' || NVL(TO_CHAR(v_gpa), 'Not available')
        );
        DBMS_OUTPUT.PUT_LINE('------------------------------------');

        FOR r IN c_transcript LOOP

            DBMS_OUTPUT.PUT_LINE(
                r.course_code || ' - ' ||
                r.course_name ||
                ' | Credits: ' || r.credits ||
                ' | Score: ' || NVL(TO_CHAR(r.score), 'Not graded') ||
                ' | Grade: ' || NVL(r.grade, 'Not assigned') ||
                ' | Status: ' || NVL(r.status, 'Unknown')
            );

            IF UPPER(r.status) = 'ACTIVE' THEN
                v_total_credits :=
                    v_total_credits + r.credits;
            END IF;

        END LOOP;

        v_tuition := tuition_for_credits(v_total_credits);

        DBMS_OUTPUT.PUT_LINE('------------------------------------');
        DBMS_OUTPUT.PUT_LINE('Active Credits: ' || v_total_credits);
        DBMS_OUTPUT.PUT_LINE(
            'Tuition: ' || reg_util_pkg.format_rwf(v_tuition)
        );
        DBMS_OUTPUT.PUT_LINE('====================================');

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            DBMS_OUTPUT.PUT_LINE(
                'Student ' || p_student_id || ' was not found.'
            );
    END student_transcript;


    PROCEDURE course_report(
        p_department VARCHAR2 DEFAULT NULL
    )
    IS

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
            WHERE course_id = p_course_id;

        v_a NUMBER;
        v_b NUMBER;
        v_c NUMBER;
        v_d NUMBER;
        v_f NUMBER;
        v_ungraded NUMBER;
        v_total NUMBER;
        v_score_total NUMBER;
        v_average NUMBER;
        v_grade VARCHAR2(2);

    BEGIN

        DBMS_OUTPUT.PUT_LINE('====================================');
        DBMS_OUTPUT.PUT_LINE('COURSE REPORT');
        DBMS_OUTPUT.PUT_LINE(
            'Department: ' || NVL(p_department, 'ALL DEPARTMENTS')
        );
        DBMS_OUTPUT.PUT_LINE('====================================');

        FOR r_course IN c_courses LOOP

            v_a := 0;
            v_b := 0;
            v_c := 0;
            v_d := 0;
            v_f := 0;
            v_ungraded := 0;
            v_total := 0;
            v_score_total := 0;
            v_average := NULL;

            FOR r_enrollment IN
                c_enrollments(r_course.course_id)
            LOOP

                IF r_enrollment.score IS NULL THEN

                    v_ungraded := v_ungraded + 1;

                ELSE

                    v_total := v_total + 1;
                    v_score_total :=
                        v_score_total + r_enrollment.score;

                    v_grade := reg_util_pkg.letter_grade(
                        r_enrollment.score
                    );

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

            IF v_total > 0 THEN
                v_average := v_score_total / v_total;
            END IF;

            DBMS_OUTPUT.PUT_LINE('------------------------------------');

            DBMS_OUTPUT.PUT_LINE(
                r_course.course_code || ' - ' ||
                r_course.course_name
            );

            DBMS_OUTPUT.PUT_LINE(
                'Department: ' || r_course.department
            );

            DBMS_OUTPUT.PUT_LINE(
                'A: ' || v_a ||
                ' | B: ' || v_b ||
                ' | C: ' || v_c ||
                ' | D: ' || v_d ||
                ' | F: ' || v_f
            );

            DBMS_OUTPUT.PUT_LINE(
                'Ungraded: ' || v_ungraded
            );

            DBMS_OUTPUT.PUT_LINE(
                'Average Score: ' ||
                NVL(TO_CHAR(ROUND(v_average, 2)), 'N/A')
            );

            DBMS_OUTPUT.PUT_LINE(
                'Seats Left: ' ||
                reg_util_pkg.seats_left(r_course.course_id)
            );

        END LOOP;

        DBMS_OUTPUT.PUT_LINE('====================================');

    END course_report;

END report_pkg;
/


SELECT object_name,
       object_type,
       status
FROM user_objects
WHERE object_name = 'REPORT_PKG'
ORDER BY object_type;



SELECT line,
       position,
       text
FROM user_errors
WHERE name = 'REPORT_PKG'
ORDER BY sequence;



SELECT student_id,
       report_pkg.tuition_for_student(student_id) AS tuition_rwf
FROM students
WHERE student_id BETWEEN 1001 AND 1010
ORDER BY student_id;



BEGIN
    report_pkg.student_transcript(1001);

    report_pkg.course_report('CS');
END;
/

