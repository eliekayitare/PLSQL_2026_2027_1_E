
SET SERVEROUTPUT ON;

-- ============================================================
-- AUCA - INSY 8311
-- ASSIGNMENT 5: REGISTRAR MODULE 2.0
-- PHASE 4: REPORT_PKG, REPORTS AND TUITION
--
-- Author: Emerance Himbazwe
-- Student ID: 28769
--
-- Public elements:
-- 1. tuition_for_student
-- 2. tuition_for_credits
-- 3. student_transcript
-- 4. course_report
-- 5. audit_report
-- ============================================================


-- ============================================================
-- 4.1 PACKAGE SPECIFICATION
-- ============================================================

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

    -- Assignment 6, Phase 4:
    -- Displays enrollment audit records from a given timestamp.
    PROCEDURE audit_report(
        p_since IN TIMESTAMP DEFAULT TRUNC(SYSTIMESTAMP)
    );

END report_pkg;
/


-- ============================================================
-- PACKAGE BODY
-- ============================================================

CREATE OR REPLACE PACKAGE BODY report_pkg AS


    -- ========================================================
    -- 4.1.1 TUITION FOR CREDITS
    -- ========================================================

    FUNCTION tuition_for_credits(
        p_credits IN NUMBER
    ) RETURN NUMBER
    IS
    BEGIN

        RETURN NVL(p_credits, 0)
               * reg_constants_pkg.c_tuition_per_credit;

    END tuition_for_credits;


    -- ========================================================
    -- 4.1.2 TUITION FOR STUDENT
    -- ========================================================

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
          AND e.status = reg_constants_pkg.c_enrollment_status_active;

        RETURN tuition_for_credits(v_total_credits);

    END tuition_for_student;


    -- ========================================================
    -- 4.2 STUDENT TRANSCRIPT
    -- ========================================================

    PROCEDURE student_transcript(
        p_student_id IN NUMBER
    )
    IS

        CURSOR c_transcript IS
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
            ORDER BY c.course_code;

        v_student_name VARCHAR2(200);
        v_gpa STUDENTS.GPA%TYPE;
        v_total_credits NUMBER := 0;
        v_tuition NUMBER;

    BEGIN

        SELECT
            first_name || ' ' || last_name,
            gpa
        INTO
            v_student_name,
            v_gpa
        FROM students
        WHERE student_id = p_student_id;

        DBMS_OUTPUT.PUT_LINE('STUDENT TRANSCRIPT');

        DBMS_OUTPUT.PUT_LINE(
            'Student: ' || v_student_name
        );

        DBMS_OUTPUT.PUT_LINE(
            'Student ID: ' || p_student_id
        );

        DBMS_OUTPUT.PUT_LINE(
            '------------------------------------------------------------------------------------------'
        );

        DBMS_OUTPUT.PUT_LINE(
            RPAD('Course Code', 13) || ' | ' ||
            RPAD('Course Name', 32) || ' | ' ||
            LPAD('Credits', 7) || ' | ' ||
            LPAD('Score', 12) || ' | ' ||
            RPAD('Grade', 12)
        );

        DBMS_OUTPUT.PUT_LINE(
            '------------------------------------------------------------------------------------------'
        );

        FOR r IN c_transcript LOOP

            DBMS_OUTPUT.PUT_LINE(
                RPAD(r.course_code, 13) || ' | ' ||
                RPAD(SUBSTR(r.course_name, 1, 32), 32) || ' | ' ||
                LPAD(TO_CHAR(r.credits), 7) || ' | ' ||
                LPAD(
                    NVL(TO_CHAR(r.score), 'Not graded'),
                    12
                ) || ' | ' ||
                RPAD(
                    NVL(r.grade, 'Not graded'),
                    12
                )
            );

            v_total_credits :=
                v_total_credits + NVL(r.credits, 0);

        END LOOP;

        v_tuition := tuition_for_student(p_student_id);

        DBMS_OUTPUT.PUT_LINE(
            '------------------------------------------------------------------------------------------'
        );

        DBMS_OUTPUT.PUT_LINE(
            'GPA: ' || NVL(TO_CHAR(v_gpa), 'Not available')
        );

        DBMS_OUTPUT.PUT_LINE(
            'Total credits: ' || v_total_credits
        );

        DBMS_OUTPUT.PUT_LINE(
            'Tuition: ' || reg_util_pkg.format_rwf(v_tuition)
        );

    END student_transcript;


    -- ========================================================
    -- 4.3 COURSE REPORT
    -- ========================================================

    PROCEDURE course_report(
        p_department IN VARCHAR2 DEFAULT NULL
    )
    IS

        -- Explicit outer cursor over courses.
        CURSOR c_courses IS
            SELECT
                course_id,
                course_code,
                course_name,
                department
            FROM courses
            WHERE p_department IS NULL
               OR UPPER(department) = UPPER(p_department)
            ORDER BY department, course_code;

        -- Parameterized inner cursor over enrollments.
        CURSOR c_enrollments(
            p_course_id IN NUMBER
        )
        IS
            SELECT score
            FROM enrollments
            WHERE course_id = p_course_id;

        v_course_id courses.course_id%TYPE;
        v_course_code courses.course_code%TYPE;
        v_course_name courses.course_name%TYPE;
        v_course_department courses.department%TYPE;

        v_score enrollments.score%TYPE;
        v_grade VARCHAR2(1);

        v_a_count NUMBER;
        v_b_count NUMBER;
        v_c_count NUMBER;
        v_d_count NUMBER;
        v_f_count NUMBER;
        v_ungraded_count NUMBER;

        v_seats_left NUMBER;

    BEGIN

        DBMS_OUTPUT.PUT_LINE('COURSE REPORT');

        IF p_department IS NULL THEN

            DBMS_OUTPUT.PUT_LINE(
                'Department: All departments'
            );

        ELSE

            DBMS_OUTPUT.PUT_LINE(
                'Department: ' || p_department
            );

        END IF;

        DBMS_OUTPUT.PUT_LINE(
            '============================================================'
        );

        -- Open the outer cursor.
        OPEN c_courses;

        LOOP

            FETCH c_courses INTO
                v_course_id,
                v_course_code,
                v_course_name,
                v_course_department;

            EXIT WHEN c_courses%NOTFOUND;

            -- Reset grade counters for each course.
            v_a_count := 0;
            v_b_count := 0;
            v_c_count := 0;
            v_d_count := 0;
            v_f_count := 0;
            v_ungraded_count := 0;

            -- Get available seats.
            v_seats_left :=
                reg_util_pkg.seats_left(v_course_id);

            DBMS_OUTPUT.PUT_LINE(CHR(10));

            DBMS_OUTPUT.PUT_LINE(
                'Course: ' || v_course_code ||
                ' - ' || v_course_name
            );

            DBMS_OUTPUT.PUT_LINE(
                'Department: ' || v_course_department
            );

            DBMS_OUTPUT.PUT_LINE(
                'Seats left: ' ||
                NVL(TO_CHAR(v_seats_left), 'Unknown')
            );

            -- Open inner cursor for the current course.
            OPEN c_enrollments(v_course_id);

            LOOP

                FETCH c_enrollments INTO v_score;

                EXIT WHEN c_enrollments%NOTFOUND;

                IF v_score IS NULL THEN

                    v_ungraded_count :=
                        v_ungraded_count + 1;

                ELSE

                    v_grade :=
                        reg_util_pkg.letter_grade(v_score);

                    CASE v_grade

                        WHEN 'A' THEN
                            v_a_count := v_a_count + 1;

                        WHEN 'B' THEN
                            v_b_count := v_b_count + 1;

                        WHEN 'C' THEN
                            v_c_count := v_c_count + 1;

                        WHEN 'D' THEN
                            v_d_count := v_d_count + 1;

                        WHEN 'F' THEN
                            v_f_count := v_f_count + 1;

                    END CASE;

                END IF;

            END LOOP;

            CLOSE c_enrollments;

            DBMS_OUTPUT.PUT_LINE(
                'Grade Distribution:'
            );

            DBMS_OUTPUT.PUT_LINE(
                'A: ' || v_a_count ||
                ' | B: ' || v_b_count ||
                ' | C: ' || v_c_count ||
                ' | D: ' || v_d_count ||
                ' | F: ' || v_f_count ||
                ' | Ungraded: ' || v_ungraded_count
            );

        END LOOP;

        -- Close the outer cursor.
        CLOSE c_courses;

        DBMS_OUTPUT.PUT_LINE(CHR(10));

        DBMS_OUTPUT.PUT_LINE(
            '================ END OF COURSE REPORT ================'
        );

    END course_report;


    -- ========================================================
    -- 4.4 AUDIT REPORT
    -- Assignment 6 - Phase 4
    --
    -- Requirements:
    -- 1. Explicit outer cursor using OPEN, FETCH and CLOSE.
    -- 2. Parameterized inner cursor.
    -- 3. Inner cursor processed using a cursor FOR loop.
    -- 4. Display student name and course code.
    -- 5. Display each enrollment audit change.
    -- 6. Count inserts, updates and deletes using CASE.
    -- ========================================================

    PROCEDURE audit_report(
        p_since IN TIMESTAMP DEFAULT TRUNC(SYSTIMESTAMP)
    )
    IS

        -- Explicit outer cursor:
        -- Finds distinct enrollments with audit records
        -- since the supplied timestamp.
        CURSOR c_enrollments IS
            SELECT DISTINCT
                ea.enrollment_id,
                s.first_name || ' ' || s.last_name AS student_name,
                c.course_code
            FROM enrollment_audit ea
            JOIN students s
                ON ea.student_id = s.student_id
            JOIN courses c
                ON ea.course_id = c.course_id
            WHERE ea.changed_at >= p_since
            ORDER BY ea.enrollment_id;

        -- Parameterized inner cursor:
        -- Retrieves the audit records for one enrollment.
        CURSOR c_audit_rows(
            p_enrollment_id IN NUMBER
        )
        IS
            SELECT
                audit_id,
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

        -- Variables for the outer cursor.
        v_enrollment_id enrollment_audit.enrollment_id%TYPE;
        v_student_name VARCHAR2(200);
        v_course_code courses.course_code%TYPE;

        -- Summary counters.
        v_enrollment_count NUMBER := 0;
        v_insert_count NUMBER := 0;
        v_update_count NUMBER := 0;
        v_delete_count NUMBER := 0;

    BEGIN

        DBMS_OUTPUT.PUT_LINE('ENROLLMENT AUDIT REPORT');

        DBMS_OUTPUT.PUT_LINE(
            'Since: ' ||
            TO_CHAR(p_since, 'DD-MON-YYYY HH24:MI:SS')
        );

        DBMS_OUTPUT.PUT_LINE(
            '============================================================'
        );

        -- Open the explicit outer cursor.
        OPEN c_enrollments;

        LOOP

            FETCH c_enrollments
            INTO
                v_enrollment_id,
                v_student_name,
                v_course_code;

            EXIT WHEN c_enrollments%NOTFOUND;

            v_enrollment_count := v_enrollment_count + 1;

            DBMS_OUTPUT.PUT_LINE(CHR(10));

            DBMS_OUTPUT.PUT_LINE(
                'Enrollment ' || v_enrollment_id ||
                ' | ' || v_student_name ||
                ' | ' || v_course_code
            );

            -- Process the parameterized inner cursor
            -- using a cursor FOR loop.
            FOR r IN c_audit_rows(v_enrollment_id) LOOP

                DBMS_OUTPUT.PUT_LINE(
                    r.action ||
                    ' | score ' ||
                    NVL(TO_CHAR(r.old_score), 'NULL') ||
                    ' -> ' ||
                    NVL(TO_CHAR(r.new_score), 'NULL') ||
                    ' | grade ' ||
                    NVL(r.old_grade, 'NULL') ||
                    ' -> ' ||
                    NVL(r.new_grade, 'NULL') ||
                    ' | status ' ||
                    NVL(r.old_status, 'NULL') ||
                    ' -> ' ||
                    NVL(r.new_status, 'NULL') ||
                    ' | by ' ||
                    r.changed_by ||
                    ' at ' ||
                    TO_CHAR(r.changed_at, 'HH24:MI:SS')
                );

                -- Count each action using CASE inside the loop.
                CASE r.action

                    WHEN 'I' THEN
                        v_insert_count := v_insert_count + 1;

                    WHEN 'U' THEN
                        v_update_count := v_update_count + 1;

                    WHEN 'D' THEN
                        v_delete_count := v_delete_count + 1;

                END CASE;

            END LOOP;

        END LOOP;

        -- Close the explicit outer cursor.
        CLOSE c_enrollments;

        -- Print the report summary.
        DBMS_OUTPUT.PUT_LINE(CHR(10));

        DBMS_OUTPUT.PUT_LINE(
            '============================================================'
        );

        DBMS_OUTPUT.PUT_LINE('AUDIT REPORT SUMMARY');

        DBMS_OUTPUT.PUT_LINE(
            'Enrollments reported: ' || v_enrollment_count
        );

        DBMS_OUTPUT.PUT_LINE(
            'Inserts: ' || v_insert_count
        );

        DBMS_OUTPUT.PUT_LINE(
            'Updates: ' || v_update_count
        );

        DBMS_OUTPUT.PUT_LINE(
            'Deletes: ' || v_delete_count
        );

        DBMS_OUTPUT.PUT_LINE(
            '============================================================'
        );

    END audit_report;


END report_pkg;
/

-- ============================================================
-- END OF REPORT_PKG
-- ============================================================
