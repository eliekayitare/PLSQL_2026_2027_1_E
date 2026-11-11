
-- ============================================================
-- ASSIGNMENT 4: AUCA REGISTRAR MODULE
-- PHASE 3: BATCH PROCESSING AND REPORTS
-- QUESTION 3.1: PR_RECALCULATE_ALL_GPAS
-- AUTHOR: ISARO RUBAGUMYA ROXANE
-- STUDENT ID: 28762
-- ============================================================

-- PURPOSE:
-- RECALCULATE GPA FOR ACTIVE STUDENTS WHO HAVE
-- AT LEAST THE SPECIFIED NUMBER OF GRADED COURSES.
--
-- PARAMETERS:
-- P_MIN_GRADED IN NUMBER DEFAULT 1
-- P_CHANGED OUT NUMBER
-- P_UNCHANGED OUT NUMBER
--
-- RULES: R7, R8, R9
-- USES: PR_RECALCULATE_GPA

CREATE OR REPLACE PROCEDURE pr_recalculate_all_gpas(
    p_min_graded IN NUMBER DEFAULT 1,
    p_changed OUT NUMBER,
    p_unchanged OUT NUMBER
)
IS
    v_old_gpa students.gpa%TYPE;
    v_new_gpa students.gpa%TYPE;
BEGIN
    p_changed := 0;
    p_unchanged := 0;

    -- LOOP THROUGH ALL ACTIVE STUDENTS
    FOR stud IN (
        SELECT
            s.student_id,
            (
                SELECT COUNT(*)
                FROM enrollments e
                WHERE e.student_id = s.student_id
                  AND e.score IS NOT NULL
            ) AS graded_count
        FROM students s
        WHERE s.status = 'Active'
    )
    LOOP
        -- RECALCULATE ONLY IF THE STUDENT HAS
        -- THE REQUIRED NUMBER OF GRADED COURSES
        IF stud.graded_count >= p_min_graded THEN

            pr_recalculate_gpa(
                p_student_id => stud.student_id,
                p_old_gpa => v_old_gpa,
                p_new_gpa => v_new_gpa
            );

            -- COUNT CHANGED AND UNCHANGED GPAS
            IF NVL(v_old_gpa, -1) <> NVL(v_new_gpa, -1) THEN
                p_changed := p_changed + 1;
            ELSE
                p_unchanged := p_unchanged + 1;
            END IF;

        END IF;
    END LOOP;
END pr_recalculate_all_gpas;
/

-- ============================================================
-- QUESTION 3.1: PR_RECALCULATE_ALL_GPAS TESTING
-- ============================================================

SET SERVEROUTPUT ON;

SAVEPOINT before_q31_test;

DECLARE
    v_changed NUMBER;
    v_unchanged NUMBER;
BEGIN
    -- TEST 1: USE THE DEFAULT MINIMUM OF 1 GRADED COURSE
    pr_recalculate_all_gpas(
        p_changed => v_changed,
        p_unchanged => v_unchanged
    );

    DBMS_OUTPUT.PUT_LINE('TEST 1: DEFAULT MINIMUM GRADED COURSES');
    DBMS_OUTPUT.PUT_LINE('GPAS CHANGED: ' || v_changed);
    DBMS_OUTPUT.PUT_LINE('GPAS UNCHANGED: ' || v_unchanged);

    -- TEST 2: REQUIRE AT LEAST 3 GRADED COURSES
    pr_recalculate_all_gpas(
        p_min_graded => 3,
        p_changed => v_changed,
        p_unchanged => v_unchanged
    );

    DBMS_OUTPUT.PUT_LINE('TEST 2: MINIMUM 3 GRADED COURSES');
    DBMS_OUTPUT.PUT_LINE('GPAS CHANGED: ' || v_changed);
    DBMS_OUTPUT.PUT_LINE('GPAS UNCHANGED: ' || v_unchanged);
END;
/

-- UNDO TEST CHANGES
ROLLBACK TO before_q31_test;

-- ============================================================
-- END OF QUESTION 3.1
-- ============================================================


-- ===========================================
-- QUESTION 3.2: PR_COURSE_REPORT
-- PURPOSE: DISPLAY COURSE REPORTS BY DEPARTMENT
-- PARAMETERS:
-- P_DEPARTMENT IN VARCHAR2 DEFAULT NULL
-- CURSORS:
-- EXPLICIT OUTER CURSOR FOR COURSES
-- PARAMETERIZED INNER CURSOR FOR ENROLLMENTS
-- RULES: R6, R7, R9
-- AUTHOR: ISARO RUBAGUMYA ROXANE
-- STUDENT ID: 28762
-- ===========================================

CREATE OR REPLACE PROCEDURE pr_course_report(
    p_department IN VARCHAR2 DEFAULT NULL
)
IS
    -- EXPLICIT OUTER CURSOR
    CURSOR c_courses IS
        SELECT course_id,
               course_code,
               course_name,
               instructor,
               department
        FROM courses
        WHERE p_department IS NULL
           OR department = p_department
        ORDER BY department, course_code;

    -- PARAMETERIZED INNER CURSOR
    CURSOR c_enrollments(p_course_id courses.course_id%TYPE) IS
        SELECT score, grade
        FROM enrollments
        WHERE course_id = p_course_id
          AND score IS NOT NULL;

    v_course c_courses%ROWTYPE;

    v_seats_left NUMBER;
    v_graded_count NUMBER;
    v_score_sum NUMBER;
    v_average_score NUMBER;

    v_a NUMBER;
    v_b NUMBER;
    v_c NUMBER;
    v_d NUMBER;
    v_f NUMBER;

    -- DEPARTMENT TOTALS
    v_total_courses NUMBER := 0;
    v_total_graded NUMBER := 0;
    v_total_score NUMBER := 0;

    v_total_a NUMBER := 0;
    v_total_b NUMBER := 0;
    v_total_c NUMBER := 0;
    v_total_d NUMBER := 0;
    v_total_f NUMBER := 0;

BEGIN
    DBMS_OUTPUT.PUT_LINE('==============================================');
    DBMS_OUTPUT.PUT_LINE(
        'COURSE REPORT: ' || NVL(p_department, 'ALL DEPARTMENTS')
    );
    DBMS_OUTPUT.PUT_LINE('==============================================');

    -- OPEN OUTER CURSOR
    OPEN c_courses;

    LOOP
        FETCH c_courses INTO v_course;
        EXIT WHEN c_courses%NOTFOUND;

        -- RESET COURSE VALUES
        v_graded_count := 0;
        v_score_sum := 0;
        v_average_score := NULL;

        v_a := 0;
        v_b := 0;
        v_c := 0;
        v_d := 0;
        v_f := 0;

        -- GET AVAILABLE SEATS
        v_seats_left := fn_seats_left(v_course.course_id);

        -- PROCESS ENROLLMENTS FOR THE CURRENT COURSE
        FOR enr IN c_enrollments(v_course.course_id)
        LOOP
            v_graded_count := v_graded_count + 1;
            v_score_sum := v_score_sum + enr.score;

            -- COUNT GRADE DISTRIBUTION USING CASE
            CASE enr.grade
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
                ELSE
                    NULL;
            END CASE;
        END LOOP;

        -- CALCULATE COURSE AVERAGE
        IF v_graded_count > 0 THEN
            v_average_score := ROUND(
                v_score_sum / v_graded_count, 2
            );
        END IF;

        -- DISPLAY COURSE REPORT
        DBMS_OUTPUT.PUT_LINE('----------------------------------------------');
        DBMS_OUTPUT.PUT_LINE(
            'COURSE: ' || v_course.course_code ||
            ' - ' || v_course.course_name
        );

        DBMS_OUTPUT.PUT_LINE(
            'INSTRUCTOR: ' ||
            NVL(v_course.instructor, 'NOT ASSIGNED')
        );

        DBMS_OUTPUT.PUT_LINE('SEATS LEFT: ' || v_seats_left);
        DBMS_OUTPUT.PUT_LINE('GRADED ENROLLMENTS: ' || v_graded_count);

        DBMS_OUTPUT.PUT_LINE(
            'AVERAGE SCORE: ' ||
            NVL(TO_CHAR(v_average_score), 'N/A')
        );

        DBMS_OUTPUT.PUT_LINE(
            'GRADES: A=' || v_a ||
            ', B=' || v_b ||
            ', C=' || v_c ||
            ', D=' || v_d ||
            ', F=' || v_f
        );

        -- UPDATE DEPARTMENT TOTALS
        v_total_courses := v_total_courses + 1;
        v_total_graded := v_total_graded + v_graded_count;
        v_total_score := v_total_score + v_score_sum;

        v_total_a := v_total_a + v_a;
        v_total_b := v_total_b + v_b;
        v_total_c := v_total_c + v_c;
        v_total_d := v_total_d + v_d;
        v_total_f := v_total_f + v_f;

    END LOOP;

    -- CLOSE OUTER CURSOR
    CLOSE c_courses;

    -- DISPLAY DEPARTMENT TOTAL
    DBMS_OUTPUT.PUT_LINE('==============================================');
    DBMS_OUTPUT.PUT_LINE('DEPARTMENT TOTAL');
    DBMS_OUTPUT.PUT_LINE('COURSES: ' || v_total_courses);
    DBMS_OUTPUT.PUT_LINE('GRADED ENROLLMENTS: ' || v_total_graded);

    IF v_total_graded > 0 THEN
        DBMS_OUTPUT.PUT_LINE(
            'AVERAGE SCORE: ' ||
            ROUND(v_total_score / v_total_graded, 2)
        );
    ELSE
        DBMS_OUTPUT.PUT_LINE('AVERAGE SCORE: N/A');
    END IF;

    DBMS_OUTPUT.PUT_LINE(
        'GRADES: A=' || v_total_a ||
        ', B=' || v_total_b ||
        ', C=' || v_total_c ||
        ', D=' || v_total_d ||
        ', F=' || v_total_f
    );

    DBMS_OUTPUT.PUT_LINE('==============================================');

    IF v_total_courses = 0 THEN
        DBMS_OUTPUT.PUT_LINE('NO COURSES FOUND FOR THIS DEPARTMENT.');
    END IF;

END pr_course_report;
/

-- ===========================================
-- TESTS FOR QUESTION 3.2
-- ===========================================

SET SERVEROUTPUT ON;

-- TEST 1: POSITIONAL NOTATION
BEGIN
    DBMS_OUTPUT.PUT_LINE('TEST 1: COMPUTER SCIENCE');
    pr_course_report('Computer Science');
END;
/

-- TEST 2: NAMED NOTATION
BEGIN
    DBMS_OUTPUT.PUT_LINE('TEST 2: ENGLISH');
    pr_course_report(p_department => 'English');
END;
/

-- TEST 3: DEFAULT PARAMETER
BEGIN
    DBMS_OUTPUT.PUT_LINE('TEST 3: ALL DEPARTMENTS');
    pr_course_report;
END;
/


