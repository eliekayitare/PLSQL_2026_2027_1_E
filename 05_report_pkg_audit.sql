
-- =====================================================
-- AUCA REGISTRAR MODULE - ASSIGNMENT 6
-- PHASE 4: AUDIT REPORT
-- Student: Ishimwe Vanessa
-- Student ID: 27968
-- =====================================================

SET SERVEROUTPUT ON;

-- =====================================================
-- TASK 4.1: REPORT_PKG SPECIFICATION
-- =====================================================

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

    PROCEDURE audit_report(
        p_since IN TIMESTAMP DEFAULT TRUNC(SYSTIMESTAMP)
    );

END report_pkg;
/

-- =====================================================
-- TASK 4.2: REPORT_PKG BODY
-- =====================================================

CREATE OR REPLACE PACKAGE BODY report_pkg AS

    -- TUITION FOR CREDITS

    FUNCTION tuition_for_credits(
        p_credits IN NUMBER
    ) RETURN NUMBER IS
    BEGIN
        IF p_credits IS NULL OR p_credits < 0 THEN
            RETURN NULL;
        END IF;

        RETURN p_credits *
               reg_constants_pkg.c_tuition_per_credit;
    END tuition_for_credits;


    -- TUITION FOR STUDENT

    FUNCTION tuition_for_student(
        p_student_id IN NUMBER
    ) RETURN NUMBER IS

        v_total_credits NUMBER;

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


    -- STUDENT TRANSCRIPT

    PROCEDURE student_transcript(
        p_student_id IN NUMBER
    ) IS

        v_student_name VARCHAR2(200);
        v_student_gpa students.gpa%TYPE;
        v_total_credits NUMBER := 0;
        v_tuition NUMBER;

    BEGIN
        SELECT reg_util_pkg.student_name(student_id),
               gpa
        INTO v_student_name,
             v_student_gpa
        FROM students
        WHERE student_id = p_student_id;

        DBMS_OUTPUT.PUT_LINE('========================================');
        DBMS_OUTPUT.PUT_LINE('STUDENT TRANSCRIPT');
        DBMS_OUTPUT.PUT_LINE('========================================');
        DBMS_OUTPUT.PUT_LINE('Student ID: ' || p_student_id);
        DBMS_OUTPUT.PUT_LINE('Student: ' || v_student_name);
        DBMS_OUTPUT.PUT_LINE('COURSE DETAILS');

        FOR r IN (
            SELECT c.course_code,
                   c.course_name,
                   c.credits,
                   e.score
            FROM enrollments e
            JOIN courses c
                ON c.course_id = e.course_id
            WHERE e.student_id = p_student_id
              AND e.status = reg_constants_pkg.c_enrollment_active
            ORDER BY c.course_code
        )
        LOOP
            v_total_credits := v_total_credits + r.credits;

            DBMS_OUTPUT.PUT_LINE(
                r.course_code || ' | ' ||
                r.course_name || ' | Credits: ' ||
                r.credits || ' | Score: ' ||
                NVL(TO_CHAR(r.score), 'Not graded') ||
                ' | Grade: ' ||
                NVL(reg_util_pkg.letter_grade(r.score), 'N/A')
            );
        END LOOP;

        v_tuition := tuition_for_student(p_student_id);

        DBMS_OUTPUT.PUT_LINE('GPA: ' || v_student_gpa);
        DBMS_OUTPUT.PUT_LINE('Total credits: ' || v_total_credits);
        DBMS_OUTPUT.PUT_LINE(
            'Tuition: ' || reg_util_pkg.format_rwf(v_tuition)
        );

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            DBMS_OUTPUT.PUT_LINE(
                'Student ' || p_student_id || ' not found.'
            );

    END student_transcript;


    -- COURSE REPORT

    PROCEDURE course_report(
        p_department IN VARCHAR2 DEFAULT NULL
    ) IS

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
            SELECT e.score
            FROM enrollments e
            WHERE e.course_id = p_course_id
              AND e.status = reg_constants_pkg.c_enrollment_active;

        v_course c_courses%ROWTYPE;
        v_total NUMBER;
        v_grade_a NUMBER;
        v_grade_b NUMBER;
        v_grade_c NUMBER;
        v_grade_d NUMBER;
        v_grade_f NUMBER;
        v_ungraded NUMBER;
        v_score NUMBER;

    BEGIN
        DBMS_OUTPUT.PUT_LINE('COURSE REPORT');
        DBMS_OUTPUT.PUT_LINE(
            'Department: ' || NVL(p_department, 'ALL DEPARTMENTS')
        );

        OPEN c_courses;

        LOOP
            FETCH c_courses INTO v_course;
            EXIT WHEN c_courses%NOTFOUND;

            v_total := 0;
            v_grade_a := 0;
            v_grade_b := 0;
            v_grade_c := 0;
            v_grade_d := 0;
            v_grade_f := 0;
            v_ungraded := 0;

            DBMS_OUTPUT.PUT_LINE(
                v_course.course_code || ' - ' ||
                v_course.course_name
            );

            DBMS_OUTPUT.PUT_LINE(
                'Seats left: ' ||
                reg_util_pkg.seats_left(v_course.course_id)
            );

            OPEN c_enrollments(v_course.course_id);

            LOOP
                FETCH c_enrollments INTO v_score;
                EXIT WHEN c_enrollments%NOTFOUND;

                v_total := v_total + 1;

                IF v_score IS NULL THEN
                    v_ungraded := v_ungraded + 1;
                ELSE
                    CASE reg_util_pkg.letter_grade(v_score)
                        WHEN 'A' THEN v_grade_a := v_grade_a + 1;
                        WHEN 'B' THEN v_grade_b := v_grade_b + 1;
                        WHEN 'C' THEN v_grade_c := v_grade_c + 1;
                        WHEN 'D' THEN v_grade_d := v_grade_d + 1;
                        WHEN 'F' THEN v_grade_f := v_grade_f + 1;
                    END CASE;
                END IF;
            END LOOP;

            CLOSE c_enrollments;

            DBMS_OUTPUT.PUT_LINE(
                'Active enrollments: ' || v_total
            );

            DBMS_OUTPUT.PUT_LINE(
                'A: ' || v_grade_a ||
                ' | B: ' || v_grade_b ||
                ' | C: ' || v_grade_c ||
                ' | D: ' || v_grade_d ||
                ' | F: ' || v_grade_f ||
                ' | Not graded: ' || v_ungraded
            );

        END LOOP;

        CLOSE c_courses;

    END course_report;


    -- =================================================
    -- TASK 4.3: AUDIT REPORT
    -- Explicit outer cursor and parameterized inner cursor
    -- =================================================

    PROCEDURE audit_report(
        p_since IN TIMESTAMP DEFAULT TRUNC(SYSTIMESTAMP)
    ) IS

        -- Outer cursor: distinct enrollments with audit rows

        CURSOR c_enrollments IS
            SELECT DISTINCT
                   a.enrollment_id,
                   reg_util_pkg.student_name(a.student_id)
                       AS student_name,
                   c.course_code
            FROM enrollment_audit a
            JOIN courses c
                ON c.course_id = a.course_id
            WHERE a.changed_at >= p_since
            ORDER BY a.enrollment_id;

        -- Inner cursor: audit history for one enrollment

        CURSOR c_audit(p_enrollment_id NUMBER) IS
            SELECT action,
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

        v_inserts NUMBER := 0;
        v_updates NUMBER := 0;
        v_deletes NUMBER := 0;

    BEGIN
        DBMS_OUTPUT.PUT_LINE('========================================');
        DBMS_OUTPUT.PUT_LINE('ENROLLMENT AUDIT REPORT');
        DBMS_OUTPUT.PUT_LINE('========================================');

        -- Explicit OPEN, FETCH and CLOSE

        OPEN c_enrollments;

        LOOP
            FETCH c_enrollments INTO v_enrollment;
            EXIT WHEN c_enrollments%NOTFOUND;

            DBMS_OUTPUT.PUT_LINE('');
            DBMS_OUTPUT.PUT_LINE(
                'Enrollment ' || v_enrollment.enrollment_id ||
                ' | ' || v_enrollment.student_name ||
                ' | ' || v_enrollment.course_code
            );

            -- Parameterized inner cursor FOR loop

            FOR r IN c_audit(v_enrollment.enrollment_id)
            LOOP
                DBMS_OUTPUT.PUT_LINE(
                    '  ' || r.action ||
                    ' | score ' ||
                    NVL(TO_CHAR(r.old_score), 'NULL') ||
                    ' -> ' ||
                    NVL(TO_CHAR(r.new_score), 'NULL') ||
                    ' | grade ' ||
                    NVL(r.old_grade, 'NULL') ||
                    ' -> ' ||
                    NVL(r.new_grade, 'NULL') ||
                    ' | by ' || r.changed_by ||
                    ' at ' ||
                    TO_CHAR(r.changed_at, 'HH24:MI:SS')
                );

                -- Count audit actions using CASE

                CASE r.action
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

        DBMS_OUTPUT.PUT_LINE('');
        DBMS_OUTPUT.PUT_LINE('========================================');
        DBMS_OUTPUT.PUT_LINE('AUDIT SUMMARY');
        DBMS_OUTPUT.PUT_LINE('Inserts: ' || v_inserts);
        DBMS_OUTPUT.PUT_LINE('Updates: ' || v_updates);
        DBMS_OUTPUT.PUT_LINE('Deletes: ' || v_deletes);
        DBMS_OUTPUT.PUT_LINE('========================================');

    END audit_report;

END report_pkg;
/

-- =====================================================
-- TASK 4.4: TEST AUDIT REPORT
-- =====================================================

BEGIN
    report_pkg.audit_report;
END;
/

-- =====================================================
-- TASK 4.5: CHECK PACKAGE STATUS
-- =====================================================

SELECT
    object_name,
    object_type,
    status
FROM user_objects
WHERE object_name = 'REPORT_PKG'
ORDER BY object_type;

-- =====================================================
-- CHECK COMPILATION ERRORS
-- =====================================================

SELECT
    name,
    type,
    line,
    position,
    text
FROM user_errors
WHERE name = 'REPORT_PKG'
ORDER BY sequence;

-- =====================================================
-- END OF PHASE 4
-- =====================================================
