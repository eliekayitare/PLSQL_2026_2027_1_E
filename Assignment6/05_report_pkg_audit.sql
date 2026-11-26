
-- ============================================================
-- INSY 8311 - DATABASE DEVELOPMENT WITH PL/SQL
-- ASSIGNMENT 6
-- PHASE 4: AUDIT REPORT
--
-- File: 05_report_pkg_audit.sql
-- Author: ISARO ROXANE
-- Student ID: 28762
-- Schema: LECTURER
-- Database: XEPDB1
--
-- PURPOSE:
-- Extend the Assignment 5 REPORT_PKG with AUDIT_REPORT.
--
-- REQUIREMENTS:
-- 4.1 - Explicit outer cursor: OPEN, FETCH, CLOSE
-- 4.1 - Parameterized inner cursor
-- 4.1 - Cursor FOR loop for audit rows
-- 4.1 - Chronological audit output
-- 4.1 - INSERT, UPDATE and DELETE counts using CASE
-- ============================================================

SET SERVEROUTPUT ON;

-- ============================================================
-- PART 1: RE-CREATE REPORT_PKG SPECIFICATION
-- Existing Assignment 5 functions and procedures are retained.
-- New procedure: AUDIT_REPORT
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

    -- New Phase 4 procedure.
    PROCEDURE audit_report(
        p_since IN TIMESTAMP DEFAULT TRUNC(SYSTIMESTAMP)
    );

END report_pkg;
/

-- ============================================================
-- PART 2: RE-CREATE REPORT_PKG BODY
-- Existing Assignment 5 functionality is preserved.
-- ============================================================

CREATE OR REPLACE PACKAGE BODY report_pkg AS

    -- --------------------------------------------------------
    -- Existing function: tuition_for_credits
    -- Calculates tuition for a given number of credits.
    -- --------------------------------------------------------

    FUNCTION tuition_for_credits(
        p_credits IN NUMBER
    ) RETURN NUMBER
    IS
    BEGIN
        RETURN p_credits * reg_constants_pkg.c_tuition_per_credit;
    END tuition_for_credits;


    -- --------------------------------------------------------
    -- Existing function: tuition_for_student
    -- Calculates tuition for a student's Active enrollments.
    -- --------------------------------------------------------

    FUNCTION tuition_for_student(
        p_student_id IN NUMBER
    ) RETURN NUMBER
    IS
        v_total_credits NUMBER;
    BEGIN

        SELECT NVL(SUM(c.credits), 0)
        INTO v_total_credits
        FROM enrollments e
        JOIN courses c ON e.course_id = c.course_id
        WHERE e.student_id = p_student_id
        AND e.status = reg_constants_pkg.c_enrollment_status_active;

        RETURN tuition_for_credits(v_total_credits);

    END tuition_for_student;


    -- --------------------------------------------------------
    -- Existing procedure: student_transcript
    -- Displays a student's transcript and tuition information.
    -- --------------------------------------------------------

    PROCEDURE student_transcript(
        p_student_id IN NUMBER
    )
    IS
        v_student_name VARCHAR2(100);
        v_gpa NUMBER;
        v_total_credits NUMBER;
        v_tuition NUMBER;

    BEGIN

        v_student_name := reg_util_pkg.student_name(p_student_id);

        IF v_student_name IS NULL THEN
            DBMS_OUTPUT.PUT_LINE('Student not found.');
            RETURN;
        END IF;

        DBMS_OUTPUT.PUT_LINE('STUDENT TRANSCRIPT');
        DBMS_OUTPUT.PUT_LINE('Student: ' || v_student_name);
        DBMS_OUTPUT.PUT_LINE('--------------------------------');

        FOR r IN (
            SELECT
                c.course_code,
                c.course_name,
                c.credits,
                e.score,
                e.grade
            FROM enrollments e
            JOIN courses c ON e.course_id = c.course_id
            WHERE e.student_id = p_student_id
            ORDER BY c.course_code
        )
        LOOP

            DBMS_OUTPUT.PUT_LINE(
                r.course_code || ' - ' ||
                r.course_name || ' | Credits: ' ||
                r.credits || ' | Score: ' ||
                NVL(TO_CHAR(r.score), 'Not graded') ||
                ' | Grade: ' ||
                NVL(r.grade, 'Not graded')
            );

        END LOOP;

        SELECT gpa
        INTO v_gpa
        FROM students
        WHERE student_id = p_student_id;

        SELECT NVL(SUM(c.credits), 0)
        INTO v_total_credits
        FROM enrollments e
        JOIN courses c ON e.course_id = c.course_id
        WHERE e.student_id = p_student_id
        AND e.status = reg_constants_pkg.c_enrollment_status_active;

        v_tuition := tuition_for_student(p_student_id);

        DBMS_OUTPUT.PUT_LINE('--------------------------------');

        DBMS_OUTPUT.PUT_LINE(
            'GPA: ' || NVL(TO_CHAR(v_gpa), 'Not available')
        );

        DBMS_OUTPUT.PUT_LINE(
            'Total Credits: ' || v_total_credits
        );

        DBMS_OUTPUT.PUT_LINE(
            'Tuition: ' || reg_util_pkg.format_rwf(v_tuition)
        );

    END student_transcript;


    -- --------------------------------------------------------
    -- Existing procedure: course_report
    -- Displays course information and grade distribution.
    -- --------------------------------------------------------

    PROCEDURE course_report(
        p_department IN VARCHAR2 DEFAULT NULL
    )
    IS

        -- Outer cursor: gets courses.
        CURSOR c_courses IS
            SELECT
                course_id,
                course_code,
                course_name
            FROM courses
            WHERE p_department IS NULL
            OR department = p_department
            ORDER BY course_code;

        -- Inner parameterized cursor: gets scores for one course.
        CURSOR c_grades(p_course_id NUMBER) IS
            SELECT score
            FROM enrollments
            WHERE course_id = p_course_id;

        v_course_id NUMBER;
        v_course_code VARCHAR2(30);
        v_course_name VARCHAR2(100);

        v_grade_a NUMBER;
        v_grade_b NUMBER;
        v_grade_c NUMBER;
        v_grade_d NUMBER;
        v_grade_f NUMBER;
        v_ungraded NUMBER;

    BEGIN

        OPEN c_courses;

        LOOP

            FETCH c_courses
            INTO v_course_id, v_course_code, v_course_name;

            EXIT WHEN c_courses%NOTFOUND;

            -- Reset counts for each course.
            v_grade_a := 0;
            v_grade_b := 0;
            v_grade_c := 0;
            v_grade_d := 0;
            v_grade_f := 0;
            v_ungraded := 0;

            DBMS_OUTPUT.PUT_LINE('--------------------------------');

            DBMS_OUTPUT.PUT_LINE(
                v_course_code || ' - ' || v_course_name
            );

            DBMS_OUTPUT.PUT_LINE(
                'Seats left: ' ||
                reg_util_pkg.seats_left(v_course_id)
            );

            -- Read and count each enrollment's score.
            FOR r IN c_grades(v_course_id)
            LOOP

                IF r.score IS NULL THEN

                    v_ungraded := v_ungraded + 1;

                ELSE

                    CASE reg_util_pkg.letter_grade(r.score)

                        WHEN 'A' THEN
                            v_grade_a := v_grade_a + 1;

                        WHEN 'B' THEN
                            v_grade_b := v_grade_b + 1;

                        WHEN 'C' THEN
                            v_grade_c := v_grade_c + 1;

                        WHEN 'D' THEN
                            v_grade_d := v_grade_d + 1;

                        WHEN 'F' THEN
                            v_grade_f := v_grade_f + 1;

                    END CASE;

                END IF;

            END LOOP;

            DBMS_OUTPUT.PUT_LINE(
                'Grades: A=' || v_grade_a ||
                ', B=' || v_grade_b ||
                ', C=' || v_grade_c ||
                ', D=' || v_grade_d ||
                ', F=' || v_grade_f ||
                ', Ungraded=' || v_ungraded
            );

        END LOOP;

        CLOSE c_courses;

    EXCEPTION
        WHEN OTHERS THEN

            IF c_courses%ISOPEN THEN
                CLOSE c_courses;
            END IF;

            RAISE;

    END course_report;


    -- ========================================================
    -- NEW PHASE 4 PROCEDURE: AUDIT_REPORT
    --
    -- Purpose:
    -- Displays enrollment audit history from a given timestamp.
    --
    -- Outer cursor:
    -- Explicit OPEN, FETCH and CLOSE.
    --
    -- Inner cursor:
    -- Parameterized by p_enrollment_id.
    -- Processed using a cursor FOR loop.
    --
    -- Audit rows are displayed in chronological order.
    --
    -- Counts are calculated using CASE inside the inner loop.
    -- ========================================================

    PROCEDURE audit_report(
        p_since IN TIMESTAMP DEFAULT TRUNC(SYSTIMESTAMP)
    )
    IS

        -- ----------------------------------------------------
        -- OUTER CURSOR
        -- Gets distinct enrollments with audit records
        -- created since the requested timestamp.
        -- ----------------------------------------------------

        CURSOR c_enrollments IS
            SELECT DISTINCT
                a.enrollment_id,
                s.first_name || ' ' || s.last_name AS student_name,
                c.course_code
            FROM enrollment_audit a
            JOIN students s
                ON a.student_id = s.student_id
            JOIN courses c
                ON a.course_id = c.course_id
            WHERE a.changed_at >= p_since
            ORDER BY a.enrollment_id;


        -- ----------------------------------------------------
        -- INNER PARAMETERIZED CURSOR
        -- Gets all audit changes for one enrollment.
        -- Orders changes by time and audit ID.
        -- ----------------------------------------------------

        CURSOR c_audit(
            p_enrollment_id NUMBER
        )
        IS
            SELECT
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


        -- Variables for the outer cursor.
        v_enrollment_id enrollment_audit.enrollment_id%TYPE;
        v_student_name VARCHAR2(200);
        v_course_code courses.course_code%TYPE;

        -- Audit action counters.
        v_inserts NUMBER := 0;
        v_updates NUMBER := 0;
        v_deletes NUMBER := 0;

    BEGIN

        DBMS_OUTPUT.PUT_LINE('========================================');
        DBMS_OUTPUT.PUT_LINE('ENROLLMENT AUDIT REPORT');
        DBMS_OUTPUT.PUT_LINE(
            'Changes since: ' ||
            TO_CHAR(p_since, 'DD-MON-YYYY HH24:MI:SS')
        );
        DBMS_OUTPUT.PUT_LINE('========================================');

        -- Explicitly open the outer cursor.
        OPEN c_enrollments;

        LOOP

            -- Fetch one distinct enrollment.
            FETCH c_enrollments
            INTO
                v_enrollment_id,
                v_student_name,
                v_course_code;

            EXIT WHEN c_enrollments%NOTFOUND;

            -- Process the audit history for this enrollment.
            FOR r IN c_audit(v_enrollment_id)
            LOOP

                DBMS_OUTPUT.PUT_LINE(
                    'Enrollment ' || v_enrollment_id ||
                    ' | ' || v_student_name ||
                    ' | ' || v_course_code ||
                    ' ' || r.action ||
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


                -- Count audit actions using CASE inside the loop.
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

        -- Explicitly close the outer cursor.
        CLOSE c_enrollments;

        -- Display the final audit totals.
        DBMS_OUTPUT.PUT_LINE('----------------------------------------');
        DBMS_OUTPUT.PUT_LINE('AUDIT ACTION SUMMARY');
        DBMS_OUTPUT.PUT_LINE('Inserts: ' || v_inserts);
        DBMS_OUTPUT.PUT_LINE('Updates: ' || v_updates);
        DBMS_OUTPUT.PUT_LINE('Deletes: ' || v_deletes);
        DBMS_OUTPUT.PUT_LINE('Total changes: ' ||
            (v_inserts + v_updates + v_deletes));
        DBMS_OUTPUT.PUT_LINE('========================================');

    EXCEPTION
        WHEN OTHERS THEN

            -- Close the outer cursor if an error occurs.
            IF c_enrollments%ISOPEN THEN
                CLOSE c_enrollments;
            END IF;

            RAISE;

    END audit_report;

END report_pkg;
/

-- ============================================================
-- PART 3: VERIFY PACKAGE COMPILATION
-- ============================================================

PROMPT
PROMPT ==========================================
PROMPT PHASE 4 - PACKAGE COMPILATION VERIFICATION
PROMPT ==========================================

SELECT
    object_name,
    object_type,
    status
FROM user_objects
WHERE object_name = 'REPORT_PKG'
AND object_type IN ('PACKAGE', 'PACKAGE BODY')
ORDER BY object_type;


-- ============================================================
-- PART 4: CHECK PACKAGE COMPILATION ERRORS
-- ============================================================

PROMPT
PROMPT ==========================================
PROMPT PHASE 4 - PACKAGE ERROR CHECK
PROMPT ==========================================

SELECT
    name,
    type,
    line,
    position,
    text
FROM user_errors
WHERE name = 'REPORT_PKG'
ORDER BY type, sequence;


-- ============================================================
-- PART 5: TEST EXISTING REPORT_PKG FUNCTIONALITY
-- Confirms Assignment 5 routines still work.
-- ============================================================

PROMPT
PROMPT ==========================================
PROMPT PHASE 4 - EXISTING PACKAGE FUNCTION TESTS
PROMPT ==========================================

BEGIN

    DBMS_OUTPUT.PUT_LINE(
        'Tuition for 10 credits: ' ||
        reg_util_pkg.format_rwf(
            report_pkg.tuition_for_credits(10)
        )
    );

END;
/

BEGIN

    report_pkg.student_transcript(1010);

END;
/

BEGIN

    report_pkg.course_report;

END;
/


-- ============================================================
-- PART 6: TEST THE NEW AUDIT REPORT
--
-- A test UPDATE creates an audit row.
-- AUDIT_REPORT displays that row.
-- The transaction is rolled back afterward so that
-- the test does not change the baseline database.
-- ============================================================

PROMPT
PROMPT ==========================================
PROMPT PHASE 4 - AUDIT REPORT TEST
PROMPT ==========================================

-- Create one audit record using an existing enrollment.
UPDATE enrollments
SET score = score
WHERE enrollment_id = 1;

-- Display the audit report.
BEGIN

    report_pkg.audit_report;

END;
/

-- Inspect the test audit record before rollback.
PROMPT
PROMPT PHASE 4 - TEST AUDIT RECORD

SELECT
    audit_id,
    enrollment_id,
    action,
    old_score,
    new_score,
    old_grade,
    new_grade,
    changed_by,
    TO_CHAR(changed_at, 'DD-MON-YYYY HH24:MI:SS') AS changed_at
FROM enrollment_audit
WHERE enrollment_id = 1
AND changed_at >= TRUNC(SYSTIMESTAMP)
ORDER BY changed_at, audit_id;


-- ============================================================
-- PART 7: ROLLBACK TEST DATA
-- ============================================================

PROMPT
PROMPT ==========================================
PROMPT PHASE 4 - ROLLBACK TEST DATA
PROMPT ==========================================

ROLLBACK;

-- Confirm that the test audit row has been removed.
SELECT COUNT(*) AS remaining_test_audit_rows
FROM enrollment_audit
WHERE enrollment_id = 1
AND changed_at >= TRUNC(SYSTIMESTAMP);


-- ============================================================
-- PART 8: FINAL PACKAGE VERIFICATION
-- ============================================================

PROMPT
PROMPT ==========================================
PROMPT PHASE 4 - FINAL VERIFICATION
PROMPT ==========================================

SELECT
    object_name,
    object_type,
    status
FROM user_objects
WHERE object_name = 'REPORT_PKG'
AND object_type IN ('PACKAGE', 'PACKAGE BODY')
ORDER BY object_type;

PROMPT
PROMPT ==========================================
PROMPT PHASE 4 SCRIPT COMPLETED
PROMPT ==========================================
