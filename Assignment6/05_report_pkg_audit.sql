
-- =====================================================
-- ASSIGNMENT 6: GUARDING THE REGISTRAR DATA
-- Phase 4: Audit Reporting
-- Package: REPORT_PKG
-- Purpose: Provides tuition calculations, student
--          transcripts and enrollment audit reports.
-- Author: Mugisha Francois
-- Student ID: 20251SEN149
-- =====================================================


-- =====================================================
-- PACKAGE SPECIFICATION
-- =====================================================

CREATE OR REPLACE PACKAGE report_pkg AS

    -- Phase 4.1: Tuition functions
    FUNCTION tuition_for_student(
        p_student_id IN NUMBER
    ) RETURN NUMBER;

    FUNCTION tuition_for_credits(
        p_credits IN NUMBER
    ) RETURN NUMBER;

    -- Phase 4.2: Student transcript
    PROCEDURE student_transcript(
        p_student_id IN NUMBER
    );

    -- Phase 4.4: Enrollment audit report
    PROCEDURE audit_report(
        p_since IN TIMESTAMP DEFAULT TRUNC(SYSTIMESTAMP)
    );

END report_pkg;
/

-- =====================================================
-- PACKAGE BODY
-- =====================================================

CREATE OR REPLACE PACKAGE BODY report_pkg AS

    -- Phase 4.1: Calculates tuition using the cost per credit
    FUNCTION tuition_for_credits(
        p_credits IN NUMBER
    ) RETURN NUMBER IS
    BEGIN
        RETURN p_credits * reg_constants_pkg.c_tuition_per_credit;
    END tuition_for_credits;


    -- Phase 4.1: Calculates tuition for a student's Active enrollments
    FUNCTION tuition_for_student(
        p_student_id IN NUMBER
    ) RETURN NUMBER IS
        v_total_credits NUMBER;
    BEGIN
        SELECT NVL(SUM(c.credits), 0)
        INTO v_total_credits
        FROM enrollments e
        JOIN courses c
            ON e.course_id = c.course_id
        WHERE e.student_id = p_student_id
          AND e.status = reg_constants_pkg.c_enrollment_active_status;

        RETURN tuition_for_credits(v_total_credits);
    END tuition_for_student;


    -- Phase 4.2: Displays a student's academic transcript
    PROCEDURE student_transcript(
        p_student_id IN NUMBER
    ) IS
        v_gpa NUMBER;
        v_total_credits NUMBER;
    BEGIN
        SELECT gpa
        INTO v_gpa
        FROM students
        WHERE student_id = p_student_id;

        DBMS_OUTPUT.PUT_LINE('========================================');
        DBMS_OUTPUT.PUT_LINE('           STUDENT TRANSCRIPT');
        DBMS_OUTPUT.PUT_LINE('========================================');
        DBMS_OUTPUT.PUT_LINE('Student ID: ' || p_student_id);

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
            ORDER BY c.course_code
        ) LOOP

            DBMS_OUTPUT.PUT_LINE(
                r.course_code || ' | ' ||
                r.course_name || ' | Credits: ' ||
                r.credits || ' | Score: ' ||
                NVL(TO_CHAR(r.score), 'Not graded') ||
                ' | Grade: ' ||
                NVL(r.grade, 'Not graded')
            );

        END LOOP;

        SELECT NVL(SUM(c.credits), 0)
        INTO v_total_credits
        FROM enrollments e
        JOIN courses c
            ON e.course_id = c.course_id
        WHERE e.student_id = p_student_id;

        DBMS_OUTPUT.PUT_LINE('----------------------------------------');
        DBMS_OUTPUT.PUT_LINE('GPA: ' || NVL(TO_CHAR(v_gpa), '0'));
        DBMS_OUTPUT.PUT_LINE('Total Credits: ' || v_total_credits);

        DBMS_OUTPUT.PUT_LINE(
            'Tuition: ' ||
            reg_util_pkg.format_rwf(tuition_for_student(p_student_id))
        );

        DBMS_OUTPUT.PUT_LINE('========================================');

    END student_transcript;


    -- Phase 4.4: Displays enrollment audit history
    PROCEDURE audit_report(
        p_since IN TIMESTAMP DEFAULT TRUNC(SYSTIMESTAMP)
    ) IS

        -- Outer cursor: Gets distinct enrollments changed
        -- since the requested timestamp.
        CURSOR c_enrollments IS
            SELECT DISTINCT
                   a.enrollment_id,
                   a.student_id,
                   a.course_id,
                   s.first_name,
                   s.last_name,
                   c.course_code,
                   c.course_name
            FROM enrollment_audit a
            LEFT JOIN students s
                ON a.student_id = s.student_id
            LEFT JOIN courses c
                ON a.course_id = c.course_id
            WHERE a.changed_at >= p_since
            ORDER BY a.enrollment_id;


        -- Inner parameterized cursor: Gets audit changes
        -- belonging to one enrollment.
        CURSOR c_changes(
            p_enrollment_id IN NUMBER
        ) IS
            SELECT audit_id,
                   action,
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
        v_student_id NUMBER;
        v_course_id NUMBER;
        v_first_name VARCHAR2(50);
        v_last_name VARCHAR2(50);
        v_course_code VARCHAR2(10);
        v_course_name VARCHAR2(100);

        v_inserts NUMBER;
        v_updates NUMBER;
        v_deletes NUMBER;

    BEGIN

        DBMS_OUTPUT.PUT_LINE('========================================');
        DBMS_OUTPUT.PUT_LINE('         ENROLLMENT AUDIT REPORT');
        DBMS_OUTPUT.PUT_LINE('========================================');
        DBMS_OUTPUT.PUT_LINE(
            'Changes since: ' ||
            TO_CHAR(p_since, 'YYYY-MM-DD HH24:MI:SS')
        );

        -- Explicitly open the outer cursor.
        OPEN c_enrollments;

        LOOP

            -- Explicitly fetch the next enrollment.
            FETCH c_enrollments INTO
                v_enrollment_id,
                v_student_id,
                v_course_id,
                v_first_name,
                v_last_name,
                v_course_code,
                v_course_name;

            EXIT WHEN c_enrollments%NOTFOUND;

            DBMS_OUTPUT.PUT_LINE('----------------------------------------');
            DBMS_OUTPUT.PUT_LINE('Enrollment ID: ' || v_enrollment_id);
            DBMS_OUTPUT.PUT_LINE('Student ID: ' || v_student_id);
            DBMS_OUTPUT.PUT_LINE(
                'Student: ' ||
                NVL(v_first_name, 'Unknown') || ' ' ||
                NVL(v_last_name, 'Unknown')
            );
            DBMS_OUTPUT.PUT_LINE('Course ID: ' || v_course_id);
            DBMS_OUTPUT.PUT_LINE(
                'Course: ' ||
                NVL(v_course_code, 'Unknown') || ' - ' ||
                NVL(v_course_name, 'Unknown')
            );

            DBMS_OUTPUT.PUT_LINE('Audit Changes:');

            -- The inner parameterized cursor uses a
            -- cursor FOR loop for this enrollment.
            FOR r IN c_changes(v_enrollment_id) LOOP

                DBMS_OUTPUT.PUT_LINE(
                    '  Action: ' ||
                    CASE r.action
                        WHEN 'I' THEN 'INSERT'
                        WHEN 'U' THEN 'UPDATE'
                        WHEN 'D' THEN 'DELETE'
                    END
                );

                DBMS_OUTPUT.PUT_LINE(
                    '  Audit ID: ' || r.audit_id
                );

                DBMS_OUTPUT.PUT_LINE(
                    '  Changed By: ' || r.changed_by
                );

                DBMS_OUTPUT.PUT_LINE(
                    '  Changed At: ' ||
                    TO_CHAR(r.changed_at, 'YYYY-MM-DD HH24:MI:SS')
                );

                DBMS_OUTPUT.PUT_LINE(
                    '  Status: ' ||
                    NVL(r.old_status, 'NULL') || ' -> ' ||
                    NVL(r.new_status, 'NULL')
                );

                DBMS_OUTPUT.PUT_LINE(
                    '  Score: ' ||
                    NVL(TO_CHAR(r.old_score), 'NULL') || ' -> ' ||
                    NVL(TO_CHAR(r.new_score), 'NULL')
                );

                DBMS_OUTPUT.PUT_LINE(
                    '  Grade: ' ||
                    NVL(r.old_grade, 'NULL') || ' -> ' ||
                    NVL(r.new_grade, 'NULL')
                );

            END LOOP;

        END LOOP;

        -- Explicitly close the outer cursor.
        CLOSE c_enrollments;


        -- Count INSERT, UPDATE and DELETE audit operations
        -- using CASE expressions.
        SELECT
            COUNT(CASE WHEN action = 'I' THEN 1 END),
            COUNT(CASE WHEN action = 'U' THEN 1 END),
            COUNT(CASE WHEN action = 'D' THEN 1 END)
        INTO
            v_inserts,
            v_updates,
            v_deletes
        FROM enrollment_audit
        WHERE changed_at >= p_since;


        DBMS_OUTPUT.PUT_LINE('========================================');
        DBMS_OUTPUT.PUT_LINE('         AUDIT SUMMARY');
        DBMS_OUTPUT.PUT_LINE('========================================');
        DBMS_OUTPUT.PUT_LINE('INSERT operations: ' || v_inserts);
        DBMS_OUTPUT.PUT_LINE('UPDATE operations: ' || v_updates);
        DBMS_OUTPUT.PUT_LINE('DELETE operations: ' || v_deletes);
        DBMS_OUTPUT.PUT_LINE('========================================');

    EXCEPTION
        WHEN OTHERS THEN
            IF c_enrollments%ISOPEN THEN
                CLOSE c_enrollments;
            END IF;

            RAISE;

    END audit_report;

END report_pkg;
/
