CREATE OR REPLACE PACKAGE report_pkg AS

    FUNCTION tuition_for_student(
        p_student_id NUMBER
    ) RETURN NUMBER;

    FUNCTION tuition_for_credits(
        p_credits NUMBER
    ) RETURN NUMBER;

    PROCEDURE student_transcript(
        p_student_id IN NUMBER
    );

    PROCEDURE course_report(
        p_department IN VARCHAR2 DEFAULT NULL
    );

END report_pkg;
/
CREATE OR REPLACE PACKAGE BODY report_pkg AS

    ----------------------------------------------------------------
    -- 4.1: Tuition based on the number of credits
    ----------------------------------------------------------------
    FUNCTION tuition_for_credits(
        p_credits NUMBER
    ) RETURN NUMBER
    IS
    BEGIN
        RETURN NVL(p_credits, 0)
               * reg_constants_pkg.c_tuition_per_credit;
    END tuition_for_credits;


    ----------------------------------------------------------------
    -- 4.1: Tuition for a student's active enrollments
    -- Must call tuition_for_credits
    ----------------------------------------------------------------
    FUNCTION tuition_for_student(
        p_student_id NUMBER
    ) RETURN NUMBER
    IS
        v_total_credits NUMBER;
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


    ----------------------------------------------------------------
    -- 4.2: Print a student's transcript
    ----------------------------------------------------------------
    PROCEDURE student_transcript(
        p_student_id IN NUMBER
    )
    IS
        v_first_name  students.first_name%TYPE;
        v_last_name   students.last_name%TYPE;
        v_gpa         students.gpa%TYPE;
        v_total_credits NUMBER := 0;
        v_tuition     NUMBER := 0;
        v_found       BOOLEAN := TRUE;

        CURSOR c_transcript IS
            SELECT c.course_code,
                   c.course_name,
                   c.credits,
                   e.score,
                   e.grade
            FROM enrollments e
            JOIN courses c
              ON c.course_id = e.course_id
            WHERE e.student_id = p_student_id
            ORDER BY c.course_code;
    BEGIN
        BEGIN
            SELECT first_name, last_name, gpa
            INTO v_first_name, v_last_name, v_gpa
            FROM students
            WHERE student_id = p_student_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                v_found := FALSE;
        END;

        IF NOT v_found THEN
            DBMS_OUTPUT.PUT_LINE(
                'Student not found: ' || p_student_id
            );
            RETURN;
        END IF;

        DBMS_OUTPUT.PUT_LINE('========================================');
        DBMS_OUTPUT.PUT_LINE(
            'TRANSCRIPT: ' || v_first_name || ' ' || v_last_name
        );
        DBMS_OUTPUT.PUT_LINE('Student ID: ' || p_student_id);
        DBMS_OUTPUT.PUT_LINE('========================================');

        DBMS_OUTPUT.PUT_LINE(
            'COURSE | NAME | CREDITS | SCORE | GRADE'
        );

        FOR r IN c_transcript LOOP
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
                    ELSE NVL(
                        r.grade,
                        reg_util_pkg.letter_grade(r.score)
                    )
                END
            );
        END LOOP;

        SELECT NVL(SUM(c.credits), 0)
        INTO v_total_credits
        FROM enrollments e
        JOIN courses c
          ON c.course_id = e.course_id
        WHERE e.student_id = p_student_id
          AND UPPER(e.status) = 'ACTIVE';

        v_tuition := tuition_for_student(p_student_id);

        DBMS_OUTPUT.PUT_LINE('----------------------------------------');
        DBMS_OUTPUT.PUT_LINE('GPA: ' || NVL(TO_CHAR(v_gpa), 'N/A'));
        DBMS_OUTPUT.PUT_LINE('Total active credits: ' || v_total_credits);
        DBMS_OUTPUT.PUT_LINE(
            'Tuition: ' || reg_util_pkg.format_rwf(v_tuition)
        );
        DBMS_OUTPUT.PUT_LINE('========================================');

    END student_transcript;


    ----------------------------------------------------------------
    -- 4.3: Course report using explicit outer cursor
    -- and parameterized inner cursor
    ----------------------------------------------------------------
    PROCEDURE course_report(
        p_department IN VARCHAR2 DEFAULT NULL
    )
    IS
        CURSOR c_courses IS
            SELECT course_id,
                   course_code,
                   course_name,
                   department
            FROM courses
            WHERE p_department IS NULL
               OR UPPER(department) = UPPER(p_department)
            ORDER BY course_code;

        CURSOR c_enrollments(p_course_id NUMBER) IS
            SELECT score
            FROM enrollments
            WHERE course_id = p_course_id
              AND score IS NOT NULL;

        v_course       c_courses%ROWTYPE;
        v_grade        VARCHAR2(10);
        v_a            PLS_INTEGER;
        v_b            PLS_INTEGER;
        v_c            PLS_INTEGER;
        v_d            PLS_INTEGER;
        v_f            PLS_INTEGER;
        v_seats_left   NUMBER;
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

            v_a := 0;
            v_b := 0;
            v_c := 0;
            v_d := 0;
            v_f := 0;

            v_seats_left :=
                reg_util_pkg.seats_left(v_course.course_id);

            DBMS_OUTPUT.PUT_LINE(' ');
            DBMS_OUTPUT.PUT_LINE(
                v_course.course_code || ' - ' ||
                v_course.course_name
            );
            DBMS_OUTPUT.PUT_LINE(
                'Department: ' || v_course.department
            );
            DBMS_OUTPUT.PUT_LINE(
                'Seats left: ' || v_seats_left
            );

            FOR r IN c_enrollments(v_course.course_id) LOOP
                v_grade := reg_util_pkg.letter_grade(r.score);

                CASE v_grade
                    WHEN 'A' THEN v_a := v_a + 1;
                    WHEN 'B' THEN v_b := v_b + 1;
                    WHEN 'C' THEN v_c := v_c + 1;
                    WHEN 'D' THEN v_d := v_d + 1;
                    ELSE v_f := v_f + 1;
                END CASE;
            END LOOP;

            DBMS_OUTPUT.PUT_LINE(
                'Grade distribution: A=' || v_a ||
                ', B=' || v_b ||
                ', C=' || v_c ||
                ', D=' || v_d ||
                ', F=' || v_f
            );
        END LOOP;

        CLOSE c_courses;

        DBMS_OUTPUT.PUT_LINE(' ');
        DBMS_OUTPUT.PUT_LINE('END OF COURSE REPORT');

    EXCEPTION
        WHEN OTHERS THEN
            IF c_courses%ISOPEN THEN
                CLOSE c_courses;
            END IF;
            RAISE;
    END course_report;

END report_pkg;
/