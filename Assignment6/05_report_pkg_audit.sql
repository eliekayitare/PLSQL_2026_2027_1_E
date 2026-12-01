
-- =========================================================
-- Assignment 6: Guarding the Registrar Data - Triggers
-- Assignment 5: Registrar Module 2.0
-- Assignment 6, Phase 4: report_pkg re-created with audit_report added
-- (the Assignment 5 procedures and functions are unchanged)
-- Author: Jarwin Worquie Monboe | ID: 26233
-- =========================================================

SET SERVEROUTPUT ON;

CREATE OR REPLACE PACKAGE report_pkg AS

    -- Author: Jarwin Worquie Monboe
    -- Student ID: 26233
    -- Assignment 5: Registrar Module 2.0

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

    -- Assignment 6: report of the changes recorded in ENROLLMENT_AUDIT
    PROCEDURE audit_report(
        p_since IN TIMESTAMP DEFAULT TRUNC(SYSTIMESTAMP)
    );

END report_pkg;
/

CREATE OR REPLACE PACKAGE BODY report_pkg AS

    -- Calculate tuition for a given number of credits.
    FUNCTION tuition_for_credits(
        p_credits NUMBER
    ) RETURN NUMBER
    IS
    BEGIN
        RETURN p_credits * reg_constants_pkg.c_tuition_per_credit;
    END tuition_for_credits;


    -- Calculate tuition using Active enrollments only.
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
            ON e.course_id = c.course_id
        WHERE e.student_id = p_student_id
          AND e.status = reg_constants_pkg.c_status_active;

        RETURN tuition_for_credits(v_total_credits);
    END tuition_for_student;


    -- Display a student's academic transcript.
    PROCEDURE student_transcript(
        p_student_id IN NUMBER
    )
    IS
        v_student_name VARCHAR2(100);
        v_gpa NUMBER;
        v_total_credits NUMBER := 0;
    BEGIN
        SELECT reg_util_pkg.student_name(p_student_id), gpa
        INTO v_student_name, v_gpa
        FROM students
        WHERE student_id = p_student_id;

        DBMS_OUTPUT.PUT_LINE('======================================');
        DBMS_OUTPUT.PUT_LINE('          STUDENT TRANSCRIPT');
        DBMS_OUTPUT.PUT_LINE('======================================');
        DBMS_OUTPUT.PUT_LINE('Student ID: ' || p_student_id);
        DBMS_OUTPUT.PUT_LINE('Student Name: ' || v_student_name);
        DBMS_OUTPUT.PUT_LINE('--------------------------------------');

        FOR r IN (
            SELECT c.course_code,
                   c.course_name,
                   c.credits,
                   e.score,
                   e.grade
            FROM enrollments e
            JOIN courses c
                ON e.course_id = c.course_id
            WHERE e.student_id = p_student_id
              AND e.status = reg_constants_pkg.c_status_active
            ORDER BY c.course_code
        )
        LOOP
            DBMS_OUTPUT.PUT_LINE(
                'Course: ' || r.course_code || ' - ' || r.course_name
            );

            DBMS_OUTPUT.PUT_LINE('Credits: ' || r.credits);

            DBMS_OUTPUT.PUT_LINE(
                'Score: ' || NVL(TO_CHAR(r.score), 'Not graded')
            );

            DBMS_OUTPUT.PUT_LINE(
                'Grade: ' || NVL(r.grade, 'Not graded')
            );

            DBMS_OUTPUT.PUT_LINE('--------------------------------------');

            v_total_credits := v_total_credits + r.credits;
        END LOOP;

        DBMS_OUTPUT.PUT_LINE('GPA: ' || NVL(TO_CHAR(v_gpa), 'Not available'));
        DBMS_OUTPUT.PUT_LINE('Total Credits: ' || v_total_credits);

        DBMS_OUTPUT.PUT_LINE(
            'Total Tuition: ' ||
            reg_util_pkg.format_rwf(tuition_for_student(p_student_id))
        );

        DBMS_OUTPUT.PUT_LINE('======================================');

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            DBMS_OUTPUT.PUT_LINE('Student not found.');
    END student_transcript;


    -- Display course information and grade distribution.
    PROCEDURE course_report(
        p_department IN VARCHAR2 DEFAULT NULL
    )
    IS
        -- Outer cursor: courses in the selected department.
        CURSOR c_courses IS
            SELECT course_id,
                   course_code,
                   course_name,
                   department,
                   max_students
            FROM courses
            WHERE p_department IS NULL
               OR UPPER(department) = UPPER(p_department)
            ORDER BY course_code;

        -- Parameterized inner cursor: graded enrollments for a course.
        CURSOR c_enrollments(p_course_id NUMBER) IS
            SELECT score
            FROM enrollments
            WHERE course_id = p_course_id
              AND status = reg_constants_pkg.c_status_active
              AND score IS NOT NULL;

        v_course_id courses.course_id%TYPE;
        v_course_code courses.course_code%TYPE;
        v_course_name courses.course_name%TYPE;
        v_department courses.department%TYPE;
        v_max_students courses.max_students%TYPE;

        v_seats_left NUMBER;

        v_a NUMBER;
        v_b NUMBER;
        v_c NUMBER;
        v_d NUMBER;
        v_f NUMBER;
        v_total NUMBER;
        v_grade VARCHAR2(2);

        v_course_count NUMBER := 0;

    BEGIN
        DBMS_OUTPUT.PUT_LINE('======================================');
        DBMS_OUTPUT.PUT_LINE('             COURSE REPORT');
        DBMS_OUTPUT.PUT_LINE('======================================');

        DBMS_OUTPUT.PUT_LINE(
            'Department: ' || NVL(p_department, 'ALL DEPARTMENTS')
        );

        DBMS_OUTPUT.PUT_LINE('--------------------------------------');

        -- Explicit OPEN of the outer cursor.
        OPEN c_courses;

        LOOP
            -- Explicit FETCH of the outer cursor.
            FETCH c_courses INTO
                v_course_id,
                v_course_code,
                v_course_name,
                v_department,
                v_max_students;

            EXIT WHEN c_courses%NOTFOUND;

            v_course_count := v_course_count + 1;

            v_a := 0;
            v_b := 0;
            v_c := 0;
            v_d := 0;
            v_f := 0;
            v_total := 0;

            v_seats_left := reg_util_pkg.seats_left(v_course_id);

            DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_code);
            DBMS_OUTPUT.PUT_LINE('Name: ' || v_course_name);
            DBMS_OUTPUT.PUT_LINE('Department: ' || v_department);
            DBMS_OUTPUT.PUT_LINE('Maximum Students: ' || v_max_students);

            DBMS_OUTPUT.PUT_LINE(
                'Seats Left: ' || NVL(TO_CHAR(v_seats_left), 'N/A')
            );

            DBMS_OUTPUT.PUT_LINE('Grade Distribution:');

            -- Process graded enrollments using the parameterized cursor.
            FOR e IN c_enrollments(v_course_id)
            LOOP
                v_grade := reg_util_pkg.letter_grade(e.score);

                CASE v_grade
                    WHEN 'A' THEN v_a := v_a + 1;
                    WHEN 'B' THEN v_b := v_b + 1;
                    WHEN 'C' THEN v_c := v_c + 1;
                    WHEN 'D' THEN v_d := v_d + 1;
                    WHEN 'F' THEN v_f := v_f + 1;
                END CASE;

                v_total := v_total + 1;
            END LOOP;

            DBMS_OUTPUT.PUT_LINE('A: ' || v_a);
            DBMS_OUTPUT.PUT_LINE('B: ' || v_b);
            DBMS_OUTPUT.PUT_LINE('C: ' || v_c);
            DBMS_OUTPUT.PUT_LINE('D: ' || v_d);
            DBMS_OUTPUT.PUT_LINE('F: ' || v_f);
            DBMS_OUTPUT.PUT_LINE('Total Graded: ' || v_total);

            DBMS_OUTPUT.PUT_LINE('--------------------------------------');

        END LOOP;

        -- Explicit CLOSE of the outer cursor.
        CLOSE c_courses;

        DBMS_OUTPUT.PUT_LINE('Courses Reported: ' || v_course_count);
        DBMS_OUTPUT.PUT_LINE('======================================');

    EXCEPTION
        WHEN OTHERS THEN
            IF c_courses%ISOPEN THEN
                CLOSE c_courses;
            END IF;

            RAISE;
    END course_report;


    -- Assignment 6: audit report (explicit outer cursor, parameterised inner cursor)
    PROCEDURE audit_report(
        p_since IN TIMESTAMP DEFAULT TRUNC(SYSTIMESTAMP)
    )
    IS
        -- Outer cursor: distinct enrollments with audit rows since p_since.
        -- Student and course come from the audit rows, so deleted
        -- enrollments can be reported too.
        CURSOR c_enr IS
            SELECT DISTINCT a.enrollment_id,
                   a.student_id,
                   c.course_code
            FROM   enrollment_audit a
            JOIN   courses c ON c.course_id = a.course_id
            WHERE  a.changed_at >= p_since
            ORDER BY a.enrollment_id;

        -- Inner cursor with a parameter: the changes in the order they happened
        CURSOR c_aud(p_enrollment_id NUMBER) IS
            SELECT audit_id, action, old_status, new_status,
                   old_score, new_score, old_grade, new_grade,
                   changed_by, changed_at
            FROM   enrollment_audit
            WHERE  enrollment_id = p_enrollment_id
            AND    changed_at >= p_since
            ORDER BY audit_id;

        v_enrollment_id enrollment_audit.enrollment_id%TYPE;
        v_student_id    enrollment_audit.student_id%TYPE;
        v_course_code   courses.course_code%TYPE;

        v_inserts NUMBER := 0;
        v_updates NUMBER := 0;
        v_deletes NUMBER := 0;
    BEGIN
        DBMS_OUTPUT.PUT_LINE('======================================');
        DBMS_OUTPUT.PUT_LINE('   ENROLLMENT AUDIT REPORT since ' ||
                             TO_CHAR(p_since, 'YYYY-MM-DD HH24:MI:SS'));
        DBMS_OUTPUT.PUT_LINE('======================================');

        OPEN c_enr;
        LOOP
            FETCH c_enr INTO v_enrollment_id, v_student_id, v_course_code;
            EXIT WHEN c_enr%NOTFOUND;

            DBMS_OUTPUT.PUT_LINE(
                'Enrollment ' || v_enrollment_id || ' | ' ||
                reg_util_pkg.student_name(v_student_id) || ' | ' || v_course_code);

            FOR a IN c_aud(v_enrollment_id)
            LOOP
                DBMS_OUTPUT.PUT_LINE(
                    '  ' || a.action ||
                    ' | status ' || NVL(a.old_status, '-') || ' -> ' || NVL(a.new_status, '-') ||
                    ' | score '  || NVL(TO_CHAR(a.old_score), '-') || ' -> ' || NVL(TO_CHAR(a.new_score), '-') ||
                    ' | grade '  || NVL(a.old_grade, '-') || ' -> ' || NVL(a.new_grade, '-') ||
                    ' | by ' || a.changed_by ||
                    ' at ' || TO_CHAR(a.changed_at, 'HH24:MI:SS'));

                -- count each action with a CASE
                v_inserts := v_inserts + CASE a.action WHEN 'I' THEN 1 ELSE 0 END;
                v_updates := v_updates + CASE a.action WHEN 'U' THEN 1 ELSE 0 END;
                v_deletes := v_deletes + CASE a.action WHEN 'D' THEN 1 ELSE 0 END;
            END LOOP;
        END LOOP;
        CLOSE c_enr;

        DBMS_OUTPUT.PUT_LINE('--------------------------------------');
        DBMS_OUTPUT.PUT_LINE('Inserts: ' || v_inserts ||
                             ' | Updates: ' || v_updates ||
                             ' | Deletes: ' || v_deletes);
        DBMS_OUTPUT.PUT_LINE('======================================');

    EXCEPTION
        WHEN OTHERS THEN
            IF c_enr%ISOPEN THEN
                CLOSE c_enr;
            END IF;
            RAISE;
    END audit_report;

END report_pkg;
/

SHOW ERRORS PACKAGE report_pkg
SHOW ERRORS PACKAGE BODY report_pkg
