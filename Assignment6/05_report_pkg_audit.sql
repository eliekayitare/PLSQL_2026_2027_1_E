
-- ============================================================
-- Assignment 6 - Phase 4: Audit Report
-- Package: REPORT_PKG
-- Author: Umwali Keza Kenia
-- Student ID: 29079
-- Purpose: Tuition calculations, student transcripts,
--          course reports, and enrollment audit reports.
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

    -- Display enrollment audit history from a given timestamp.
    PROCEDURE audit_report(
        p_since IN TIMESTAMP DEFAULT TRUNC(SYSTIMESTAMP)
    );

END report_pkg;
/

CREATE OR REPLACE PACKAGE BODY report_pkg AS

    -- --------------------------------------------------------
    -- Function: tuition_for_credits
    -- --------------------------------------------------------
    FUNCTION tuition_for_credits(
        p_credits IN NUMBER
    ) RETURN NUMBER
    IS
    BEGIN
        RETURN NVL(p_credits, 0)
               * reg_constants_pkg.c_tuition_per_credit;
    END tuition_for_credits;


    -- --------------------------------------------------------
    -- Function: tuition_for_student
    -- --------------------------------------------------------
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
          ON c.course_id = e.course_id
        WHERE e.student_id = p_student_id
          AND e.status = reg_constants_pkg.c_enrollment_active;

        RETURN tuition_for_credits(v_total_credits);
    END tuition_for_student;


    -- --------------------------------------------------------
    -- Procedure: student_transcript
    -- --------------------------------------------------------
    PROCEDURE student_transcript(
        p_student_id IN NUMBER
    )
    IS
        v_student_name VARCHAR2(200);
        v_gpa students.gpa%TYPE;
        v_total_credits NUMBER := 0;
        v_tuition NUMBER := 0;
        v_found NUMBER := 0;
    BEGIN
        SELECT first_name || ' ' || last_name, gpa
        INTO v_student_name, v_gpa
        FROM students
        WHERE student_id = p_student_id;

        DBMS_OUTPUT.PUT_LINE('========================================');
        DBMS_OUTPUT.PUT_LINE('STUDENT TRANSCRIPT');
        DBMS_OUTPUT.PUT_LINE('========================================');
        DBMS_OUTPUT.PUT_LINE('Student ID: ' || p_student_id);
        DBMS_OUTPUT.PUT_LINE('Student Name: ' || v_student_name);
        DBMS_OUTPUT.PUT_LINE('----------------------------------------');

        FOR r_enrollment IN (
            SELECT c.course_code,
                   c.course_name,
                   c.credits,
                   e.score,
                   e.grade
            FROM enrollments e
            JOIN courses c
              ON c.course_id = e.course_id
            WHERE e.student_id = p_student_id
            ORDER BY c.course_code
        )
        LOOP
            v_found := v_found + 1;
            v_total_credits := v_total_credits + r_enrollment.credits;

            DBMS_OUTPUT.PUT_LINE(
                'Course: ' || r_enrollment.course_code ||
                ' | Name: ' || r_enrollment.course_name ||
                ' | Credits: ' || r_enrollment.credits ||
                ' | Score: ' ||
                CASE
                    WHEN r_enrollment.score IS NULL THEN 'Not graded'
                    ELSE TO_CHAR(r_enrollment.score)
                END ||
                ' | Grade: ' ||
                NVL(r_enrollment.grade, 'Not graded')
            );
        END LOOP;

        IF v_found = 0 THEN
            DBMS_OUTPUT.PUT_LINE('No enrollments found.');
        END IF;

        v_tuition := tuition_for_student(p_student_id);

        DBMS_OUTPUT.PUT_LINE('----------------------------------------');
        DBMS_OUTPUT.PUT_LINE(
            'GPA: ' || NVL(TO_CHAR(v_gpa), 'Not available')
        );
        DBMS_OUTPUT.PUT_LINE(
            'Total Credits: ' || v_total_credits
        );
        DBMS_OUTPUT.PUT_LINE(
            'Tuition: ' || reg_util_pkg.format_rwf(v_tuition)
        );
        DBMS_OUTPUT.PUT_LINE('========================================');

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            DBMS_OUTPUT.PUT_LINE(
                'Student ' || p_student_id || ' not found.'
            );
    END student_transcript;


    -- --------------------------------------------------------
    -- Procedure: course_report
    -- --------------------------------------------------------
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

        CURSOR c_course_enrollments(
            p_course_id NUMBER
        ) IS
            SELECT score
            FROM enrollments
            WHERE course_id = p_course_id;

        v_course c_courses%ROWTYPE;

        v_a_count NUMBER;
        v_b_count NUMBER;
        v_c_count NUMBER;
        v_d_count NUMBER;
        v_f_count NUMBER;
        v_not_graded NUMBER;
        v_total NUMBER;
        v_seats_left NUMBER;
        v_course_count NUMBER := 0;
        v_letter_grade VARCHAR2(2);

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

            v_course_count := v_course_count + 1;

            v_a_count := 0;
            v_b_count := 0;
            v_c_count := 0;
            v_d_count := 0;
            v_f_count := 0;
            v_not_graded := 0;
            v_total := 0;

            v_seats_left :=
                reg_util_pkg.seats_left(v_course.course_id);

            DBMS_OUTPUT.PUT_LINE('----------------------------------------');
            DBMS_OUTPUT.PUT_LINE(
                'Course: ' || v_course.course_code ||
                ' - ' || v_course.course_name
            );
            DBMS_OUTPUT.PUT_LINE(
                'Department: ' || v_course.department
            );
            DBMS_OUTPUT.PUT_LINE(
                'Credits: ' || v_course.credits
            );
            DBMS_OUTPUT.PUT_LINE(
                'Seats Left: ' || v_seats_left
            );
            DBMS_OUTPUT.PUT_LINE('Grade Distribution:');

            FOR r_enrollment IN c_course_enrollments(
                v_course.course_id
            )
            LOOP
                v_total := v_total + 1;

                v_letter_grade :=
                    reg_util_pkg.letter_grade(r_enrollment.score);

                IF v_letter_grade IS NULL THEN
                    v_not_graded := v_not_graded + 1;
                ELSE
                    CASE v_letter_grade
                        WHEN 'A' THEN v_a_count := v_a_count + 1;
                        WHEN 'B' THEN v_b_count := v_b_count + 1;
                        WHEN 'C' THEN v_c_count := v_c_count + 1;
                        WHEN 'D' THEN v_d_count := v_d_count + 1;
                        WHEN 'F' THEN v_f_count := v_f_count + 1;
                    END CASE;
                END IF;
            END LOOP;

            DBMS_OUTPUT.PUT_LINE('A: ' || v_a_count);
            DBMS_OUTPUT.PUT_LINE('B: ' || v_b_count);
            DBMS_OUTPUT.PUT_LINE('C: ' || v_c_count);
            DBMS_OUTPUT.PUT_LINE('D: ' || v_d_count);
            DBMS_OUTPUT.PUT_LINE('F: ' || v_f_count);
            DBMS_OUTPUT.PUT_LINE('Not graded: ' || v_not_graded);
            DBMS_OUTPUT.PUT_LINE('Total enrollments: ' || v_total);

        END LOOP;

        CLOSE c_courses;

        IF v_course_count = 0 THEN
            DBMS_OUTPUT.PUT_LINE(
                'No courses found for this department.'
            );
        END IF;

        DBMS_OUTPUT.PUT_LINE('========================================');

    EXCEPTION
        WHEN OTHERS THEN
            IF c_courses%ISOPEN THEN
                CLOSE c_courses;
            END IF;

            RAISE;
    END course_report;


    -- --------------------------------------------------------
    -- Procedure: audit_report
    -- Purpose: Display enrollment audit history since p_since.
    -- Rules: Uses an explicit outer cursor and a parameterized
    --        inner cursor. Counts I, U, and D actions.
    -- --------------------------------------------------------
    PROCEDURE audit_report(
        p_since IN TIMESTAMP DEFAULT TRUNC(SYSTIMESTAMP)
    )
    IS
        -- Explicit outer cursor:
        -- Find distinct enrollments with recent audit records.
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

        -- Parameterized inner cursor:
        -- Retrieve the audit history for one enrollment.
        CURSOR c_audit_rows(
            p_enrollment_id NUMBER
        ) IS
            SELECT audit_id,
                   action,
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

        v_enrollment c_enrollments%ROWTYPE;

        v_insert_count NUMBER := 0;
        v_update_count NUMBER := 0;
        v_delete_count NUMBER := 0;

    BEGIN
        DBMS_OUTPUT.PUT_LINE('========================================');
        DBMS_OUTPUT.PUT_LINE('ENROLLMENT AUDIT REPORT');
        DBMS_OUTPUT.PUT_LINE(
            'Since: ' || TO_CHAR(
                p_since,
                'YYYY-MM-DD HH24:MI:SS'
            )
        );
        DBMS_OUTPUT.PUT_LINE('========================================');

        -- Explicit OPEN, FETCH, and CLOSE for outer cursor.
        OPEN c_enrollments;

        LOOP
            FETCH c_enrollments INTO v_enrollment;
            EXIT WHEN c_enrollments%NOTFOUND;

            DBMS_OUTPUT.PUT_LINE(
                'Enrollment ' || v_enrollment.enrollment_id ||
                ' | ' || v_enrollment.student_name ||
                ' | ' || v_enrollment.course_code
            );

            -- Process each audit record for this enrollment.
            FOR r_audit IN c_audit_rows(
                v_enrollment.enrollment_id
            )
            LOOP
                DBMS_OUTPUT.PUT_LINE(
                    r_audit.action ||
                    ' | score ' ||
                    NVL(TO_CHAR(r_audit.old_score), 'NULL') ||
                    ' -> ' ||
                    NVL(TO_CHAR(r_audit.new_score), 'NULL') ||
                    ' | grade ' ||
                    NVL(r_audit.old_grade, 'NULL') ||
                    ' -> ' ||
                    NVL(r_audit.new_grade, 'NULL') ||
                    ' | by ' || r_audit.changed_by ||
                    ' at ' ||
                    TO_CHAR(r_audit.changed_at, 'HH24:MI:SS')
                );

                -- Count each action using CASE inside the loop.
                CASE UPPER(r_audit.action)
                    WHEN 'I' THEN
                        v_insert_count := v_insert_count + 1;
                    WHEN 'U' THEN
                        v_update_count := v_update_count + 1;
                    WHEN 'D' THEN
                        v_delete_count := v_delete_count + 1;
                END CASE;

            END LOOP;

        END LOOP;

        CLOSE c_enrollments;

        DBMS_OUTPUT.PUT_LINE('----------------------------------------');
        DBMS_OUTPUT.PUT_LINE('AUDIT SUMMARY');
        DBMS_OUTPUT.PUT_LINE('Inserts: ' || v_insert_count);
        DBMS_OUTPUT.PUT_LINE('Updates: ' || v_update_count);
        DBMS_OUTPUT.PUT_LINE('Deletes: ' || v_delete_count);
        DBMS_OUTPUT.PUT_LINE('Total changes: ' ||
            (v_insert_count + v_update_count + v_delete_count));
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
