
-- =========================================================
-- PACKAGE : report_pkg
-- Purpose : Tuition calculations and registrar reports
--           plus enrollment audit reporting
-- Public  : tuition_for_student, tuition_for_credits,
--           student_transcript, course_report, audit_report
-- Author  : Uwanyana Ornella | ID: 29204
-- =========================================================

CREATE OR REPLACE PACKAGE report_pkg AS

    -- Calculates tuition for one student
    FUNCTION tuition_for_student(
        p_student_id IN NUMBER
    ) RETURN NUMBER;

    -- Calculates tuition from the number of credits
    FUNCTION tuition_for_credits(
        p_credits IN NUMBER
    ) RETURN NUMBER;

    -- Prints the transcript of one student
    PROCEDURE student_transcript(
        p_student_id IN NUMBER
    );

    -- Prints course reports for one department or all departments
    PROCEDURE course_report(
        p_department IN VARCHAR2 DEFAULT NULL
    );

    -- Prints enrollment audit history from a given timestamp
    PROCEDURE audit_report(
        p_since IN TIMESTAMP DEFAULT TRUNC(SYSTIMESTAMP)
    );

END report_pkg;
/

-- =========================================================
-- PACKAGE BODY : report_pkg
-- =========================================================

CREATE OR REPLACE PACKAGE BODY report_pkg AS

    -- Calculates tuition using the fixed tuition rate
    FUNCTION tuition_for_credits(
        p_credits IN NUMBER
    ) RETURN NUMBER
    IS
    BEGIN
        RETURN NVL(p_credits, 0) * reg_constants_pkg.c_tuition_rate;
    END tuition_for_credits;


    -- Calculates tuition for a student's Active enrollments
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
            ON e.course_id = c.course_id
        WHERE e.student_id = p_student_id
          AND e.status = reg_constants_pkg.c_enrollment_active;

        RETURN tuition_for_credits(v_total_credits);
    END tuition_for_student;


    -- Prints a student's courses, GPA, total credits and tuition
    PROCEDURE student_transcript(
        p_student_id IN NUMBER
    )
    IS
        v_student_name  VARCHAR2(200);
        v_gpa           NUMBER;
        v_total_credits NUMBER := 0;
        v_tuition       NUMBER := 0;
    BEGIN
        SELECT reg_util_pkg.student_name(p_student_id),
               gpa
        INTO v_student_name,
             v_gpa
        FROM students
        WHERE student_id = p_student_id;

        DBMS_OUTPUT.PUT_LINE('======================================');
        DBMS_OUTPUT.PUT_LINE('STUDENT TRANSCRIPT');
        DBMS_OUTPUT.PUT_LINE('Student: ' || v_student_name);
        DBMS_OUTPUT.PUT_LINE('Student ID: ' || p_student_id);
        DBMS_OUTPUT.PUT_LINE('--------------------------------------');

        -- Cursor FOR loop over the student's enrollments
        FOR rec IN (
            SELECT c.course_code,
                   c.course_name,
                   c.credits,
                   e.score,
                   e.grade
            FROM enrollments e
            JOIN courses c
                ON e.course_id = c.course_id
            WHERE e.student_id = p_student_id
            ORDER BY c.course_code
        )
        LOOP
            DBMS_OUTPUT.PUT_LINE(
                'Course: ' || rec.course_code ||
                ' | Name: ' || rec.course_name ||
                ' | Credits: ' || rec.credits ||
                ' | Score: ' ||
                CASE
                    WHEN rec.score IS NULL THEN 'Not graded'
                    ELSE TO_CHAR(rec.score)
                END ||
                ' | Grade: ' ||
                NVL(rec.grade, 'Not graded')
            );
        END LOOP;

        -- Total credits for Active enrollments
        SELECT NVL(SUM(c.credits), 0)
        INTO v_total_credits
        FROM enrollments e
        JOIN courses c
            ON e.course_id = c.course_id
        WHERE e.student_id = p_student_id
          AND e.status = reg_constants_pkg.c_enrollment_active;

        v_tuition := tuition_for_student(p_student_id);

        DBMS_OUTPUT.PUT_LINE('--------------------------------------');
        DBMS_OUTPUT.PUT_LINE('GPA: ' || NVL(TO_CHAR(v_gpa), 'Not available'));
        DBMS_OUTPUT.PUT_LINE('Total Active Credits: ' || v_total_credits);
        DBMS_OUTPUT.PUT_LINE('Tuition: ' || reg_util_pkg.format_rwf(v_tuition));
        DBMS_OUTPUT.PUT_LINE('======================================');

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            DBMS_OUTPUT.PUT_LINE(
                'Student not found: ' || p_student_id
            );
    END student_transcript;


    -- Prints course reports using an explicit outer cursor
    -- and a parameterized inner cursor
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

        -- Parameterized cursor for enrollments in one course
        CURSOR c_enrollments(p_course_id NUMBER) IS
            SELECT score
            FROM enrollments
            WHERE course_id = p_course_id
              AND status = reg_constants_pkg.c_enrollment_active;

        v_course_id   courses.course_id%TYPE;
        v_course_code courses.course_code%TYPE;
        v_course_name courses.course_name%TYPE;
        v_department  courses.department%TYPE;

        v_score     NUMBER;
        v_grade     VARCHAR2(1);

        v_a         NUMBER;
        v_b         NUMBER;
        v_c         NUMBER;
        v_d         NUMBER;
        v_f         NUMBER;
        v_ungraded  NUMBER;

    BEGIN
        DBMS_OUTPUT.PUT_LINE('======================================');
        DBMS_OUTPUT.PUT_LINE('COURSE REPORT');
        DBMS_OUTPUT.PUT_LINE(
            'Department: ' || NVL(p_department, 'All Departments')
        );
        DBMS_OUTPUT.PUT_LINE('======================================');

        -- Explicit outer cursor: OPEN, FETCH and CLOSE
        OPEN c_courses;

        LOOP
            FETCH c_courses
            INTO v_course_id,
                 v_course_code,
                 v_course_name,
                 v_department;

            EXIT WHEN c_courses%NOTFOUND;

            v_a := 0;
            v_b := 0;
            v_c := 0;
            v_d := 0;
            v_f := 0;
            v_ungraded := 0;

            DBMS_OUTPUT.PUT_LINE('--------------------------------------');
            DBMS_OUTPUT.PUT_LINE(
                v_course_code || ' - ' || v_course_name
            );
            DBMS_OUTPUT.PUT_LINE('Department: ' || v_department);
            DBMS_OUTPUT.PUT_LINE(
                'Seats left: ' ||
                reg_util_pkg.seats_left(v_course_id)
            );

            -- Inner parameterized cursor
            OPEN c_enrollments(v_course_id);

            LOOP
                FETCH c_enrollments INTO v_score;
                EXIT WHEN c_enrollments%NOTFOUND;

                IF v_score IS NULL THEN
                    v_ungraded := v_ungraded + 1;
                ELSE
                    v_grade := reg_util_pkg.letter_grade(v_score);

                    CASE v_grade
                        WHEN 'A' THEN v_a := v_a + 1;
                        WHEN 'B' THEN v_b := v_b + 1;
                        WHEN 'C' THEN v_c := v_c + 1;
                        WHEN 'D' THEN v_d := v_d + 1;
                        WHEN 'F' THEN v_f := v_f + 1;
                    END CASE;
                END IF;
            END LOOP;

            CLOSE c_enrollments;

            DBMS_OUTPUT.PUT_LINE('Grade distribution:');
            DBMS_OUTPUT.PUT_LINE('A: ' || v_a);
            DBMS_OUTPUT.PUT_LINE('B: ' || v_b);
            DBMS_OUTPUT.PUT_LINE('C: ' || v_c);
            DBMS_OUTPUT.PUT_LINE('D: ' || v_d);
            DBMS_OUTPUT.PUT_LINE('F: ' || v_f);
            DBMS_OUTPUT.PUT_LINE('Ungraded: ' || v_ungraded);

        END LOOP;

        CLOSE c_courses;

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


    -- =====================================================
    -- AUDIT REPORT PROCEDURE
    -- Assignment 6 - Phase 4
    -- =====================================================

    PROCEDURE audit_report(
        p_since IN TIMESTAMP DEFAULT TRUNC(SYSTIMESTAMP)
    )
    IS
        -- Explicit outer cursor:
        -- Finds distinct enrollments with audit records
        CURSOR c_enrollments IS
            SELECT DISTINCT
                   a.enrollment_id,
                   a.student_id,
                   a.course_id,
                   s.first_name || ' ' || s.last_name AS student_name,
                   c.course_code
            FROM enrollment_audit a
            JOIN students s
                ON s.student_id = a.student_id
            JOIN courses c
                ON c.course_id = a.course_id
            WHERE a.changed_at >= p_since
            ORDER BY a.enrollment_id;

        -- Parameterized inner cursor
        CURSOR c_audit(p_enrollment_id NUMBER) IS
            SELECT action,
                   old_status,
                   new_status,
                   old_score,
                   new_score,
                   old_grade,
                   new_grade,
                   changed_by,
                   changed_at
            FROM enrollment_audit
            WHERE enrollment_id = p_enrollment_id
              AND changed_at >= p_since
            ORDER BY changed_at, audit_id;

        v_enrollment_id NUMBER;
        v_student_id    NUMBER;
        v_course_id     NUMBER;
        v_student_name  VARCHAR2(200);
        v_course_code   VARCHAR2(30);

        v_inserts NUMBER := 0;
        v_updates NUMBER := 0;
        v_deletes NUMBER := 0;

    BEGIN
        DBMS_OUTPUT.PUT_LINE('======================================');
        DBMS_OUTPUT.PUT_LINE('ENROLLMENT AUDIT REPORT');
        DBMS_OUTPUT.PUT_LINE(
            'Since: ' ||
            TO_CHAR(p_since, 'DD-MON-YYYY HH24:MI:SS')
        );
        DBMS_OUTPUT.PUT_LINE('======================================');

        -- Explicit outer cursor: OPEN, FETCH and CLOSE
        OPEN c_enrollments;

        LOOP
            FETCH c_enrollments
            INTO v_enrollment_id,
                 v_student_id,
                 v_course_id,
                 v_student_name,
                 v_course_code;

            EXIT WHEN c_enrollments%NOTFOUND;

            DBMS_OUTPUT.PUT_LINE(
                'Enrollment ' || v_enrollment_id ||
                ' | ' || v_student_name ||
                ' | ' || v_course_code
            );

            -- Inner cursor FOR loop
            FOR rec IN c_audit(v_enrollment_id)
            LOOP
                DBMS_OUTPUT.PUT_LINE(
                    '  ' || rec.action ||
                    ' | score ' ||
                    NVL(TO_CHAR(rec.old_score), 'NULL') ||
                    ' -> ' ||
                    NVL(TO_CHAR(rec.new_score), 'NULL') ||
                    ' | grade ' ||
                    NVL(rec.old_grade, 'NULL') ||
                    ' -> ' ||
                    NVL(rec.new_grade, 'NULL') ||
                    ' | by ' || rec.changed_by ||
                    ' at ' ||
                    TO_CHAR(rec.changed_at, 'HH24:MI:SS')
                );

                -- Count actions using CASE
                CASE rec.action
                    WHEN 'I' THEN
                        v_inserts := v_inserts + 1;
                    WHEN 'U' THEN
                        v_updates := v_updates + 1;
                    WHEN 'D' THEN
                        v_deletes := v_deletes + 1;
                END CASE;
            END LOOP;
        END LOOP;

        CLOSE c_enrollments;

        DBMS_OUTPUT.PUT_LINE('--------------------------------------');
        DBMS_OUTPUT.PUT_LINE('TOTAL INSERTS: ' || v_inserts);
        DBMS_OUTPUT.PUT_LINE('TOTAL UPDATES: ' || v_updates);
        DBMS_OUTPUT.PUT_LINE('TOTAL DELETES: ' || v_deletes);
        DBMS_OUTPUT.PUT_LINE('======================================');

    EXCEPTION
        WHEN OTHERS THEN
            IF c_enrollments%ISOPEN THEN
                CLOSE c_enrollments;
            END IF;

            RAISE;
    END audit_report;

END report_pkg;
/


SELECT object_name, object_type, status
FROM user_objects
WHERE object_name = 'REPORT_PKG'
ORDER BY object_type;


SET SERVEROUTPUT ON;

BEGIN
    UPDATE enrollments
    SET score = 92.5
    WHERE enrollment_id = 1;

    DBMS_OUTPUT.PUT_LINE('Rows updated: ' || SQL%ROWCOUNT);

    ROLLBACK;
END;
/

SELECT audit_id, enrollment_id, action,
       old_score, new_score, changed_by
FROM enrollment_audit
ORDER BY audit_id;


SET SERVEROUTPUT ON;

DECLARE
    v_audit_count NUMBER;
BEGIN
    UPDATE enrollments
    SET score = 92.5
    WHERE enrollment_id = 1;

    SELECT COUNT(*)
    INTO v_audit_count
    FROM enrollment_audit
    WHERE enrollment_id = 1
      AND action = 'U';

    DBMS_OUTPUT.PUT_LINE('Audit records found: ' || v_audit_count);

    ROLLBACK;
END;
/
