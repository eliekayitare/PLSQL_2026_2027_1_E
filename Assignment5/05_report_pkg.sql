-- ============================================
-- AUCA REGISTRAR MODULE
-- PHASE 4: REPORT_PKG
-- ============================================

SET SERVEROUTPUT ON;

-- ============================================
-- PACKAGE SPECIFICATION
-- ============================================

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

-- ============================================
-- PACKAGE BODY
-- ============================================

CREATE OR REPLACE PACKAGE BODY report_pkg AS

    -- ----------------------------------------
    -- TUITION FOR CREDITS
    -- ----------------------------------------

    FUNCTION tuition_for_credits(
        p_credits IN NUMBER
    ) RETURN NUMBER
    IS
    BEGIN
        RETURN NVL(p_credits, 0)
               * reg_constants_pkg.c_tuition_per_credit;
    END tuition_for_credits;


    -- ----------------------------------------
    -- TUITION FOR STUDENT
    -- ----------------------------------------

    FUNCTION tuition_for_student(
        p_student_id IN NUMBER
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
          AND e.status = reg_constants_pkg.c_enrollment_active;

        RETURN tuition_for_credits(v_credits);
    END tuition_for_student;


    -- ----------------------------------------
    -- STUDENT TRANSCRIPT
    -- ----------------------------------------

    PROCEDURE student_transcript(
        p_student_id IN NUMBER
    )
    IS
        v_student_name VARCHAR2(200);
        v_gpa NUMBER;
        v_total_credits NUMBER := 0;
        v_tuition NUMBER;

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
              AND e.status = reg_constants_pkg.c_enrollment_active
            ORDER BY c.course_code;

    BEGIN
        SELECT reg_util_pkg.student_name(
                   s.first_name,
                   s.last_name
               ),
               NVL(s.gpa, 0)
        INTO v_student_name,
             v_gpa
        FROM students s
        WHERE s.student_id = p_student_id;

        SELECT NVL(SUM(c.credits), 0)
        INTO v_total_credits
        FROM enrollments e
        JOIN courses c
          ON c.course_id = e.course_id
        WHERE e.student_id = p_student_id
          AND e.status = reg_constants_pkg.c_enrollment_active;

        v_tuition := tuition_for_student(p_student_id);

        DBMS_OUTPUT.PUT_LINE('==========================================');
        DBMS_OUTPUT.PUT_LINE('STUDENT TRANSCRIPT');
        DBMS_OUTPUT.PUT_LINE('==========================================');
        DBMS_OUTPUT.PUT_LINE('Student ID: ' || p_student_id);
        DBMS_OUTPUT.PUT_LINE('Student Name: ' || v_student_name);
        DBMS_OUTPUT.PUT_LINE('GPA: ' || TO_CHAR(v_gpa, '0.00'));
        DBMS_OUTPUT.PUT_LINE('------------------------------------------');

        FOR r IN c_transcript LOOP

            DBMS_OUTPUT.PUT_LINE(
                r.course_code || ' | ' ||
                r.course_name || ' | ' ||
                r.credits || ' credits | Score: ' ||
                NVL(TO_CHAR(r.score), 'Not graded') ||
                ' | Grade: ' ||
                NVL(r.grade,
                    CASE
                        WHEN r.score IS NOT NULL
                        THEN reg_util_pkg.letter_grade(r.score)
                        ELSE 'Not graded'
                    END
                )
            );

        END LOOP;

        DBMS_OUTPUT.PUT_LINE('------------------------------------------');
        DBMS_OUTPUT.PUT_LINE('Total Credits: ' || v_total_credits);
        DBMS_OUTPUT.PUT_LINE(
            'Tuition: ' || reg_util_pkg.format_rwf(v_tuition)
        );
        DBMS_OUTPUT.PUT_LINE('==========================================');

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            DBMS_OUTPUT.PUT_LINE(
                'Student not found: ' || p_student_id
            );
    END student_transcript;


    -- ----------------------------------------
    -- COURSE REPORT
    -- ----------------------------------------

    PROCEDURE course_report(
        p_department IN VARCHAR2 DEFAULT NULL
    )
    IS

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

        CURSOR c_enrollments(p_course_id NUMBER) IS
            SELECT e.student_id,
                   e.score,
                   e.grade,
                   s.first_name,
                   s.last_name
            FROM enrollments e
            JOIN students s
              ON s.student_id = e.student_id
            WHERE e.course_id = p_course_id
              AND e.status = reg_constants_pkg.c_enrollment_active
            ORDER BY e.student_id;

        v_enrolled NUMBER;
        v_a NUMBER;
        v_b NUMBER;
        v_c NUMBER;
        v_d NUMBER;
        v_f NUMBER;
        v_ungraded NUMBER;
        v_seats_left NUMBER;

    BEGIN

        DBMS_OUTPUT.PUT_LINE('==========================================');
        DBMS_OUTPUT.PUT_LINE('COURSE REPORT');
        DBMS_OUTPUT.PUT_LINE(
            'Department: ' || NVL(p_department, 'ALL DEPARTMENTS')
        );
        DBMS_OUTPUT.PUT_LINE('==========================================');

        FOR c IN c_courses LOOP

            v_enrolled := 0;
            v_a := 0;
            v_b := 0;
            v_c := 0;
            v_d := 0;
            v_f := 0;
            v_ungraded := 0;

            v_seats_left :=
                reg_util_pkg.seats_left(c.course_id);

            DBMS_OUTPUT.PUT_LINE('------------------------------------------');
            DBMS_OUTPUT.PUT_LINE(
                c.course_code || ' - ' || c.course_name
            );
            DBMS_OUTPUT.PUT_LINE(
                'Department: ' || c.department ||
                ' | Credits: ' || c.credits
            );

            FOR e IN c_enrollments(c.course_id) LOOP

                v_enrolled := v_enrolled + 1;

                DBMS_OUTPUT.PUT_LINE(
                    '  ' || e.student_id || ' - ' ||
                    reg_util_pkg.student_name(
                        e.first_name,
                        e.last_name
                    ) || ' | Score: ' ||
                    NVL(TO_CHAR(e.score), 'Not graded') ||
                    ' | Grade: ' ||
                    NVL(e.grade,
                CASE
                    WHEN e.score IS NOT NULL
                    THEN reg_util_pkg.letter_grade(e.score)
                    ELSE 'Not graded'
                END)
                );

                IF e.score IS NULL THEN
                    v_ungraded := v_ungraded + 1;
                ELSE
                    CASE reg_util_pkg.letter_grade(e.score)
                        WHEN 'A' THEN v_a := v_a + 1;
                        WHEN 'B' THEN v_b := v_b + 1;
                        WHEN 'C' THEN v_c := v_c + 1;
                        WHEN 'D' THEN v_d := v_d + 1;
                        WHEN 'F' THEN v_f := v_f + 1;
                    END CASE;
                END IF;

            END LOOP;

            DBMS_OUTPUT.PUT_LINE(
                'Enrolled: ' || v_enrolled ||
                ' / ' || c.max_students
            );

            DBMS_OUTPUT.PUT_LINE(
                'Seats Left: ' || v_seats_left
            );

            DBMS_OUTPUT.PUT_LINE(
                'Grade Distribution: A=' || v_a ||
                ', B=' || v_b ||
                ', C=' || v_c ||
                ', D=' || v_d ||
                ', F=' || v_f ||
                ', Ungraded=' || v_ungraded
            );

        END LOOP;

        DBMS_OUTPUT.PUT_LINE('==========================================');

    END course_report;

END report_pkg;
/

-- ============================================
-- VERIFY PACKAGE COMPILATION
-- ============================================

SELECT object_name,
       object_type,
       status
FROM user_objects
WHERE object_name = 'REPORT_PKG'
ORDER BY object_type;

-- ============================================
-- TEST 1: TUITION FOR STUDENTS 1001-1010
-- ============================================

SELECT s.student_id,
       s.first_name || ' ' || s.last_name AS student_name,
       NVL(
           (SELECT SUM(c.credits)
            FROM enrollments e
            JOIN courses c
              ON c.course_id = e.course_id
            WHERE e.student_id = s.student_id
              AND e.status = 'Active'),
           0
       ) AS total_credits,
       report_pkg.tuition_for_student(s.student_id) AS tuition
FROM students s
WHERE s.student_id BETWEEN 1001 AND 1010
ORDER BY s.student_id;

-- ============================================
-- TEST 2: TUITION FOR CREDITS
-- ============================================

SELECT 5 AS credits,
       report_pkg.tuition_for_credits(5) AS tuition
FROM dual;

SELECT 10 AS credits,
       report_pkg.tuition_for_credits(10) AS tuition
FROM dual;

-- ============================================
-- TEST 3: STUDENT TRANSCRIPT
-- ============================================

BEGIN
    report_pkg.student_transcript(1001);
END;
/

-- ============================================
-- TEST 4: COMPUTER SCIENCE COURSE REPORT
-- ============================================

BEGIN
    report_pkg.course_report('Computer Science');
END;
/

-- ============================================
-- TEST 5: ALL DEPARTMENTS COURSE REPORT
-- ============================================

BEGIN
    report_pkg.course_report;
END;
/









SELECT s.student_id,
       s.first_name || ' ' || s.last_name AS student_name,
       NVL(
           (SELECT SUM(c.credits)
            FROM enrollments e
            JOIN courses c
              ON c.course_id = e.course_id
            WHERE e.student_id = s.student_id
              AND e.status = 'Active'),
           0
       ) AS total_credits,
       report_pkg.tuition_for_student(s.student_id) AS tuition
FROM students s
WHERE s.student_id BETWEEN 1001 AND 1010
ORDER BY s.student_id;