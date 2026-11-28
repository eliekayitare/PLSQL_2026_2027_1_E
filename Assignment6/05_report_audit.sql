
-- =========================================================
-- ASSIGNMENT 6: PHASE 4 - AUDIT REPORT
-- Package: REPORT_PKG
-- Purpose: Tuition functions, student/course reports,
--          and enrollment audit reporting
-- Author: MANZI KEVIN | ID: 28242
-- =========================================================

SET SERVEROUTPUT ON;

-- =========================================================
-- 4.1 PACKAGE SPECIFICATION
-- =========================================================

CREATE OR REPLACE PACKAGE report_pkg AS

    -- Calculate tuition for a student
    FUNCTION tuition_for_student(
        p_student_id IN NUMBER
    ) RETURN NUMBER;

    -- Calculate tuition using total credits
    FUNCTION tuition_for_credits(
        p_credits IN NUMBER
    ) RETURN NUMBER;

    -- Display a student's academic transcript
    PROCEDURE student_transcript(
        p_student_id IN NUMBER
    );

    -- Display course reports by department
    PROCEDURE course_report(
        p_department IN VARCHAR2 DEFAULT NULL
    );

    -- Display enrollment audit history since a timestamp
    PROCEDURE audit_report(
        p_since IN TIMESTAMP DEFAULT TRUNC(SYSTIMESTAMP)
    );

END report_pkg;
/

-- =========================================================
-- 4.1, 4.2, 4.3 AND 4.4 PACKAGE BODY
-- =========================================================

CREATE OR REPLACE PACKAGE BODY report_pkg AS

    -- =====================================================
    -- CURSOR: c_courses
    -- Purpose: Retrieves courses by department.
    -- =====================================================

    CURSOR c_courses(
        p_department IN VARCHAR2
    )
    IS
        SELECT course_id,
               course_code,
               course_name,
               department
        FROM courses
        WHERE p_department IS NULL
           OR UPPER(department) = UPPER(p_department)
        ORDER BY course_code;

    -- =====================================================
    -- CURSOR: c_enrollments
    -- Purpose: Retrieves enrollment scores for one course.
    -- =====================================================

    CURSOR c_enrollments(
        p_course_id IN NUMBER
    )
    IS
        SELECT score
        FROM enrollments
        WHERE course_id = p_course_id;

    -- =====================================================
    -- FUNCTION: tuition_for_credits
    -- Purpose: Calculates tuition based on total credits.
    -- Rule: R10
    -- =====================================================

    FUNCTION tuition_for_credits(
        p_credits IN NUMBER
    ) RETURN NUMBER
    IS
    BEGIN
        IF p_credits IS NULL THEN
            RETURN 0;
        END IF;

        RETURN p_credits * reg_constants_pkg.c_tuition_rate;

    END tuition_for_credits;

    -- =====================================================
    -- FUNCTION: tuition_for_student
    -- Purpose: Calculates tuition for one student.
    -- Rule: R10 - Counts only Active enrollments.
    -- Uses: tuition_for_credits.
    -- =====================================================

    FUNCTION tuition_for_student(
        p_student_id IN NUMBER
    ) RETURN NUMBER
    IS
        v_total_credits NUMBER;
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

    -- =====================================================
    -- PROCEDURE: student_transcript
    -- Purpose: Displays a student's academic transcript.
    -- Uses: Cursor FOR loop.
    -- =====================================================

    PROCEDURE student_transcript(
        p_student_id IN NUMBER
    )
    IS
        v_student_name  VARCHAR2(200);
        v_gpa           NUMBER;
        v_total_credits NUMBER := 0;
        v_tuition       NUMBER;
    BEGIN
        SELECT reg_util_pkg.student_name(s.student_id),
               s.gpa
        INTO v_student_name,
             v_gpa
        FROM students s
        WHERE s.student_id = p_student_id;

        DBMS_OUTPUT.PUT_LINE('======================================');
        DBMS_OUTPUT.PUT_LINE('           STUDENT TRANSCRIPT');
        DBMS_OUTPUT.PUT_LINE('======================================');

        DBMS_OUTPUT.PUT_LINE('Student: ' || v_student_name);
        DBMS_OUTPUT.PUT_LINE('Student ID: ' || p_student_id);
        DBMS_OUTPUT.PUT_LINE('--------------------------------------');

        DBMS_OUTPUT.PUT_LINE(
            'COURSE | NAME | CREDITS | SCORE | GRADE'
        );

        DBMS_OUTPUT.PUT_LINE('--------------------------------------');

        FOR r IN (
            SELECT c.course_code,
                   c.course_name,
                   c.credits,
                   e.score
            FROM enrollments e
            JOIN courses c
                ON e.course_id = c.course_id
            WHERE e.student_id = p_student_id
            ORDER BY c.course_code
        )
        LOOP
            v_total_credits := v_total_credits + NVL(r.credits, 0);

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
                    ELSE reg_util_pkg.letter_grade(r.score)
                END
            );
        END LOOP;

        v_tuition := tuition_for_student(p_student_id);

        DBMS_OUTPUT.PUT_LINE('--------------------------------------');
        DBMS_OUTPUT.PUT_LINE(
            'GPA: ' || NVL(TO_CHAR(v_gpa), 'N/A')
        );
        DBMS_OUTPUT.PUT_LINE(
            'Total Credits: ' || v_total_credits
        );
        DBMS_OUTPUT.PUT_LINE(
            'Tuition: ' || reg_util_pkg.format_rwf(v_tuition)
        );
        DBMS_OUTPUT.PUT_LINE('======================================');

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            DBMS_OUTPUT.PUT_LINE(
                'Student not found: ' || p_student_id
            );
    END student_transcript;

    -- =====================================================
    -- PROCEDURE: course_report
    -- Purpose: Displays course seats and grade distribution.
    -- Uses: Explicit outer cursor and parameterized inner
    --       cursor.
    -- =====================================================

    PROCEDURE course_report(
        p_department IN VARCHAR2 DEFAULT NULL
    )
    IS
        r_course       c_courses%ROWTYPE;
        v_score        NUMBER;
        v_grade        VARCHAR2(2);

        v_a            NUMBER := 0;
        v_b            NUMBER := 0;
        v_c            NUMBER := 0;
        v_d            NUMBER := 0;
        v_f            NUMBER := 0;
        v_ungraded     NUMBER := 0;

        v_seats        NUMBER;
        v_course_count NUMBER := 0;
    BEGIN
        DBMS_OUTPUT.PUT_LINE('======================================');
        DBMS_OUTPUT.PUT_LINE('              COURSE REPORT');
        DBMS_OUTPUT.PUT_LINE(
            'Department: ' || NVL(p_department, 'All Departments')
        );
        DBMS_OUTPUT.PUT_LINE('======================================');

        -- Explicit outer cursor: OPEN, FETCH and CLOSE
        OPEN c_courses(p_department);

        LOOP
            FETCH c_courses INTO r_course;
            EXIT WHEN c_courses%NOTFOUND;

            v_course_count := v_course_count + 1;

            -- Reset grade counters for each course
            v_a := 0;
            v_b := 0;
            v_c := 0;
            v_d := 0;
            v_f := 0;
            v_ungraded := 0;

            v_seats := reg_util_pkg.seats_left(r_course.course_id);

            DBMS_OUTPUT.PUT_LINE('--------------------------------------');
            DBMS_OUTPUT.PUT_LINE(
                'Course: ' || r_course.course_code
            );
            DBMS_OUTPUT.PUT_LINE(
                'Name: ' || r_course.course_name
            );
            DBMS_OUTPUT.PUT_LINE(
                'Department: ' || r_course.department
            );
            DBMS_OUTPUT.PUT_LINE(
                'Seats Left: ' || NVL(TO_CHAR(v_seats), 'N/A')
            );

            -- Parameterized inner cursor
            OPEN c_enrollments(r_course.course_id);

            LOOP
                FETCH c_enrollments INTO v_score;
                EXIT WHEN c_enrollments%NOTFOUND;

                IF v_score IS NULL THEN
                    v_ungraded := v_ungraded + 1;
                ELSE
                    v_grade := reg_util_pkg.letter_grade(v_score);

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

            CLOSE c_enrollments;

            DBMS_OUTPUT.PUT_LINE('Grade Distribution:');
            DBMS_OUTPUT.PUT_LINE('A: ' || v_a);
            DBMS_OUTPUT.PUT_LINE('B: ' || v_b);
            DBMS_OUTPUT.PUT_LINE('C: ' || v_c);
            DBMS_OUTPUT.PUT_LINE('D: ' || v_d);
            DBMS_OUTPUT.PUT_LINE('F: ' || v_f);
            DBMS_OUTPUT.PUT_LINE('Ungraded: ' || v_ungraded);

        END LOOP;

        CLOSE c_courses;

        IF v_course_count = 0 THEN
            DBMS_OUTPUT.PUT_LINE('No courses found.');
        END IF;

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
    -- PROCEDURE: audit_report
    -- Purpose: Displays enrollment audit history since
    --          the supplied timestamp.
    --
    -- Requirements:
    -- 1. Distinct enrollments with audit entries.
    -- 2. Explicit outer cursor using OPEN, FETCH and CLOSE.
    -- 3. Parameterized inner cursor.
    -- 4. Cursor FOR loop for audit records.
    -- 5. Chronological audit history.
    -- 6. Count INSERT, UPDATE and DELETE actions.
    -- =====================================================

    PROCEDURE audit_report(
        p_since IN TIMESTAMP DEFAULT TRUNC(SYSTIMESTAMP)
    )
    IS
        -- Outer cursor: identifies distinct audited enrollments
        CURSOR c_audited_enrollments
        IS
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

        -- Inner parameterized cursor: retrieves changes
        -- belonging to one enrollment.
        CURSOR c_audit_rows(
            p_enrollment_id IN NUMBER
        )
        IS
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

        -- Record variable for the outer cursor
        r_enrollment c_audited_enrollments%ROWTYPE;

        -- Action counters
        v_insert_count NUMBER := 0;
        v_update_count NUMBER := 0;
        v_delete_count NUMBER := 0;
        v_total_count  NUMBER := 0;
        v_enrollment_count NUMBER := 0;

    BEGIN
        DBMS_OUTPUT.PUT_LINE('================================================');
        DBMS_OUTPUT.PUT_LINE('              ENROLLMENT AUDIT REPORT');
        DBMS_OUTPUT.PUT_LINE('================================================');
        DBMS_OUTPUT.PUT_LINE(
            'Audit records since: ' ||
            TO_CHAR(p_since, 'YYYY-MM-DD HH24:MI:SS')
        );

        -- Explicit outer cursor: OPEN
        OPEN c_audited_enrollments;

        LOOP
            -- Explicit outer cursor: FETCH
            FETCH c_audited_enrollments INTO r_enrollment;

            EXIT WHEN c_audited_enrollments%NOTFOUND;

            v_enrollment_count := v_enrollment_count + 1;

            DBMS_OUTPUT.PUT_LINE('------------------------------------------------');
            DBMS_OUTPUT.PUT_LINE(
                'Enrollment ID: ' || r_enrollment.enrollment_id
            );
            DBMS_OUTPUT.PUT_LINE(
                'Student: ' || r_enrollment.student_name
            );
            DBMS_OUTPUT.PUT_LINE(
                'Course: ' || r_enrollment.course_code
            );
            DBMS_OUTPUT.PUT_LINE('Audit Changes:');

            -- Parameterized inner cursor FOR loop
            FOR r_audit IN c_audit_rows(r_enrollment.enrollment_id)
            LOOP
                v_total_count := v_total_count + 1;

                -- Count each action using CASE
                CASE r_audit.action
                    WHEN 'I' THEN
                        v_insert_count := v_insert_count + 1;
                    WHEN 'U' THEN
                        v_update_count := v_update_count + 1;
                    WHEN 'D' THEN
                        v_delete_count := v_delete_count + 1;
                END CASE;

                DBMS_OUTPUT.PUT_LINE(
                    'Action: ' || r_audit.action
                );

                DBMS_OUTPUT.PUT_LINE(
                    'Old Score: ' ||
                    NVL(TO_CHAR(r_audit.old_score), 'NULL') ||
                    ' | New Score: ' ||
                    NVL(TO_CHAR(r_audit.new_score), 'NULL')
                );

                DBMS_OUTPUT.PUT_LINE(
                    'Old Grade: ' ||
                    NVL(r_audit.old_grade, 'NULL') ||
                    ' | New Grade: ' ||
                    NVL(r_audit.new_grade, 'NULL')
                );

                DBMS_OUTPUT.PUT_LINE(
                    'Old Status: ' ||
                    NVL(r_audit.old_status, 'NULL') ||
                    ' | New Status: ' ||
                    NVL(r_audit.new_status, 'NULL')
                );

                DBMS_OUTPUT.PUT_LINE(
                    'Changed By: ' || r_audit.changed_by
                );

                DBMS_OUTPUT.PUT_LINE(
                    'Changed At: ' ||
                    TO_CHAR(
                        r_audit.changed_at,
                        'YYYY-MM-DD HH24:MI:SS.FF'
                    )
                );

                DBMS_OUTPUT.PUT_LINE('................................................');
            END LOOP;

        END LOOP;

        -- Explicit outer cursor: CLOSE
        CLOSE c_audited_enrollments;

        DBMS_OUTPUT.PUT_LINE('================================================');
        DBMS_OUTPUT.PUT_LINE('             AUDIT ACTION SUMMARY');
        DBMS_OUTPUT.PUT_LINE('================================================');
        DBMS_OUTPUT.PUT_LINE('Audited Enrollments: ' || v_enrollment_count);
        DBMS_OUTPUT.PUT_LINE('INSERT actions: ' || v_insert_count);
        DBMS_OUTPUT.PUT_LINE('UPDATE actions: ' || v_update_count);
        DBMS_OUTPUT.PUT_LINE('DELETE actions: ' || v_delete_count);
        DBMS_OUTPUT.PUT_LINE('Total Audit Records: ' || v_total_count);
        DBMS_OUTPUT.PUT_LINE('================================================');

        IF v_total_count = 0 THEN
            DBMS_OUTPUT.PUT_LINE(
                'No enrollment audit records found for this period.'
            );
        END IF;

    EXCEPTION
        WHEN OTHERS THEN
            IF c_audited_enrollments%ISOPEN THEN
                CLOSE c_audited_enrollments;
            END IF;

            RAISE;
    END audit_report;

END report_pkg;
/

-- =========================================================
-- TESTING AND VERIFICATION
-- =========================================================

-- Check package specification and body compilation status

SELECT
    object_name,
    object_type,
    status
FROM user_objects
WHERE object_name = 'REPORT_PKG'
ORDER BY object_type;

-- Show detailed compilation errors, if any

SELECT
    line,
    position,
    text
FROM user_errors
WHERE name = 'REPORT_PKG'
ORDER BY sequence;

-- =========================================================
-- TEST 4.1: Tuition for students 1001 to 1010
-- =========================================================

SELECT
    s.student_id,
    s.first_name || ' ' || s.last_name AS student_name,
    NVL(b.total_credits, 0) AS active_credits,
    NVL(b.total_credits, 0) * reg_constants_pkg.c_tuition_rate
        AS phase_0_baseline_tuition,
    report_pkg.tuition_for_student(s.student_id)
        AS package_tuition,
    report_pkg.tuition_for_student(s.student_id)
        - (NVL(b.total_credits, 0) * reg_constants_pkg.c_tuition_rate)
        AS difference
FROM students s
LEFT JOIN (
    SELECT
        e.student_id,
        SUM(c.credits) AS total_credits
    FROM enrollments e
    JOIN courses c
        ON e.course_id = c.course_id
    WHERE e.status = reg_constants_pkg.c_enrollment_active
    GROUP BY e.student_id
) b
    ON b.student_id = s.student_id
WHERE s.student_id BETWEEN 1001 AND 1010
ORDER BY s.student_id;

-- Test tuition_for_credits directly

SELECT
    12 AS credits,
    report_pkg.tuition_for_credits(12) AS tuition
FROM dual;

-- =========================================================
-- TEST 4.2: Student transcript
-- =========================================================

BEGIN
    report_pkg.student_transcript(1001);
END;
/

-- =========================================================
-- TEST 4.3: Computer Science course report
-- =========================================================

BEGIN
    report_pkg.course_report('Computer Science');
END;
/

-- Test all departments

BEGIN
    report_pkg.course_report;
END;
/

-- =========================================================
-- TEST 4.4: Enrollment audit report
-- Uses today's audit records by default.
-- =========================================================

BEGIN
    report_pkg.audit_report;
END;
/

-- To retrieve audit history from a specific timestamp,
-- replace the timestamp below with the required date/time.

-- BEGIN
--     report_pkg.audit_report(
--         TO_TIMESTAMP('2026-11-27 00:00:00',
--                      'YYYY-MM-DD HH24:MI:SS')
--     );
-- END;
-- /
