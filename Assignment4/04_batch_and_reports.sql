-- ============================================================
-- PHASE 3 - QUESTION 3.1
-- PROCEDURE: pr_recalculate_all_gpas
-- Purpose: Recalculates GPAs for eligible Active students.
-- Parameters:
--   p_min_graded IN - Minimum number of graded courses.
--   p_changed OUT - Number of students whose GPA changed.
--   p_unchanged OUT - Number of students whose GPA stayed the same.
-- Returns: Counts through OUT parameters.
-- Rules: R7, R8. Reuses pr_recalculate_gpa for GPA updates.
-- Author: Umwali Keza Kenia | ID: 29079
-- ============================================================

CREATE OR REPLACE PROCEDURE pr_recalculate_all_gpas (
    p_min_graded IN NUMBER DEFAULT 1,
    p_changed OUT NUMBER,
    p_unchanged OUT NUMBER
)
IS
    v_old_gpa students.gpa%TYPE;
    v_new_gpa students.gpa%TYPE;

    -- Select Active students who meet the graded-course requirement.
    CURSOR c_active_students IS
        SELECT s.student_id
        FROM students s
        WHERE s.status = 'Active'
          AND (
              SELECT COUNT(e.score)
              FROM enrollments e
              WHERE e.student_id = s.student_id
          ) >= p_min_graded;

BEGIN
    p_changed := 0;
    p_unchanged := 0;

    -- Process each eligible student.
    FOR student_rec IN c_active_students LOOP

        pr_recalculate_gpa(
            student_rec.student_id,
            v_old_gpa,
            v_new_gpa
        );

        -- Count changed and unchanged GPAs.
        IF NVL(v_old_gpa, -1) <> NVL(v_new_gpa, -1) THEN
            p_changed := p_changed + 1;
        ELSE
            p_unchanged := p_unchanged + 1;
        END IF;

    END LOOP;
END;
/

TEST 1 - Default parameter (1 graded course)
Students with changed GPA: 49
Students with unchanged GPA: 1
TEST 2 - Minimum of 3 graded courses
Students with changed GPA: 5
Students with unchanged GPA: 1


PL/SQL procedure successfully completed.


-- ============================================================
-- PHASE 3 - QUESTION 3.2
-- PROCEDURE: pr_course_report
-- Purpose: Displays course details, graded enrollment statistics,
--          grade distribution, and department totals.
-- Parameters:
--   p_department IN - Optional department name; NULL shows all.
-- Returns: Displays the report using DBMS_OUTPUT.
-- Rules: Uses an explicit outer cursor with OPEN, FETCH, CLOSE
--        and an inner parameterized cursor.
-- Author: Umwali Keza Kenia | ID: 29079
-- ============================================================

CREATE OR REPLACE PROCEDURE pr_course_report (
    p_department IN VARCHAR2 DEFAULT NULL
)
IS
    CURSOR c_courses IS
        SELECT course_id, course_code, course_name,
               instructor, department
        FROM courses
        WHERE p_department IS NULL
           OR department = p_department
        ORDER BY department, course_code;

    CURSOR c_enrollments (p_course_id courses.course_id%TYPE) IS
        SELECT score, grade
        FROM enrollments
        WHERE course_id = p_course_id;

    v_course_rec c_courses%ROWTYPE;

    v_seats_left NUMBER;
    v_graded_count NUMBER;
    v_total_score NUMBER;
    v_average_score NUMBER;

    v_grade_a NUMBER;
    v_grade_b NUMBER;
    v_grade_c NUMBER;
    v_grade_d NUMBER;
    v_grade_f NUMBER;

    v_current_department courses.department%TYPE;
    v_department_courses NUMBER := 0;
    v_department_graded NUMBER := 0;
    v_department_score NUMBER := 0;

BEGIN
    DBMS_OUTPUT.PUT_LINE('========================================');
    DBMS_OUTPUT.PUT_LINE('             COURSE REPORT');
    DBMS_OUTPUT.PUT_LINE('========================================');

    IF p_department IS NOT NULL THEN
        DBMS_OUTPUT.PUT_LINE('Department: ' || p_department);
    ELSE
        DBMS_OUTPUT.PUT_LINE('Department: All Departments');
    END IF;

    v_current_department := NULL;

    -- Explicitly open the outer course cursor.
    OPEN c_courses;

    LOOP
        -- Explicitly fetch the next course.
        FETCH c_courses INTO v_course_rec;

        EXIT WHEN c_courses%NOTFOUND;

        -- Display totals when the department changes.
        IF v_current_department IS NOT NULL
           AND v_current_department <> v_course_rec.department THEN

            DBMS_OUTPUT.PUT_LINE('--- Department Total: '
                                 || v_current_department || ' ---');
            DBMS_OUTPUT.PUT_LINE('Total courses: '
                                 || v_department_courses);
            DBMS_OUTPUT.PUT_LINE('Total graded enrollments: '
                                 || v_department_graded);

            IF v_department_graded > 0 THEN
                DBMS_OUTPUT.PUT_LINE('Department average score: '
                    || ROUND(v_department_score / v_department_graded, 2));
            ELSE
                DBMS_OUTPUT.PUT_LINE('Department average score: N/A');
            END IF;

            v_department_courses := 0;
            v_department_graded := 0;
            v_department_score := 0;
        END IF;

        v_current_department := v_course_rec.department;

        v_graded_count := 0;
        v_total_score := 0;

        v_grade_a := 0;
        v_grade_b := 0;
        v_grade_c := 0;
        v_grade_d := 0;
        v_grade_f := 0;

        v_seats_left := fn_seats_left(v_course_rec.course_id);

        -- Inner parameterized cursor for course enrollments.
        FOR enrollment_rec IN c_enrollments(v_course_rec.course_id) LOOP

            IF enrollment_rec.score IS NOT NULL THEN
                v_graded_count := v_graded_count + 1;
                v_total_score := v_total_score + enrollment_rec.score;

                CASE enrollment_rec.grade
                    WHEN 'A' THEN v_grade_a := v_grade_a + 1;
                    WHEN 'B' THEN v_grade_b := v_grade_b + 1;
                    WHEN 'C' THEN v_grade_c := v_grade_c + 1;
                    WHEN 'D' THEN v_grade_d := v_grade_d + 1;
                    WHEN 'F' THEN v_grade_f := v_grade_f + 1;
                    ELSE NULL;
                END CASE;
            END IF;

        END LOOP;

        IF v_graded_count > 0 THEN
            v_average_score := ROUND(v_total_score / v_graded_count, 2);
        ELSE
            v_average_score := NULL;
        END IF;

        DBMS_OUTPUT.PUT_LINE('----------------------------------------');
        DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_rec.course_code
                             || ' - ' || v_course_rec.course_name);
        DBMS_OUTPUT.PUT_LINE('Instructor: ' || v_course_rec.instructor);
        DBMS_OUTPUT.PUT_LINE('Seats left: ' || v_seats_left);
        DBMS_OUTPUT.PUT_LINE('Graded enrollments: ' || v_graded_count);

        IF v_average_score IS NOT NULL THEN
            DBMS_OUTPUT.PUT_LINE('Average score: ' || v_average_score);
        ELSE
            DBMS_OUTPUT.PUT_LINE('Average score: N/A');
        END IF;

        DBMS_OUTPUT.PUT_LINE(
            'Grade distribution: A=' || v_grade_a ||
            ', B=' || v_grade_b ||
            ', C=' || v_grade_c ||
            ', D=' || v_grade_d ||
            ', F=' || v_grade_f
        );

        v_department_courses := v_department_courses + 1;
        v_department_graded := v_department_graded + v_graded_count;
        v_department_score := v_department_score + v_total_score;

    END LOOP;

    -- Explicitly close the outer course cursor.
    CLOSE c_courses;

    -- Display the final department totals.
    IF v_current_department IS NOT NULL THEN
        DBMS_OUTPUT.PUT_LINE('========================================');
        DBMS_OUTPUT.PUT_LINE('--- Department Total: '
                             || v_current_department || ' ---');
        DBMS_OUTPUT.PUT_LINE('Total courses: ' || v_department_courses);
        DBMS_OUTPUT.PUT_LINE('Total graded enrollments: '
                             || v_department_graded);

        IF v_department_graded > 0 THEN
            DBMS_OUTPUT.PUT_LINE('Department average score: '
                || ROUND(v_department_score / v_department_graded, 2));
        ELSE
            DBMS_OUTPUT.PUT_LINE('Department average score: N/A');
        END IF;
    END IF;

    DBMS_OUTPUT.PUT_LINE('========================================');
    DBMS_OUTPUT.PUT_LINE('           END OF COURSE REPORT');
    DBMS_OUTPUT.PUT_LINE('========================================');

END;
/


-- ============================================================
-- TESTING Q3.2: COURSE REPORT
-- Purpose: Test the report for Computer Science, English,
--          and all departments.
-- Expected: Display course details, seats left, graded counts,
--           average scores, grade distributions, and totals.
-- ============================================================

SET SERVEROUTPUT ON;
SET LINESIZE 150;

BEGIN
    -- TEST 1: Positional notation for Computer Science.
    DBMS_OUTPUT.PUT_LINE(CHR(10) || 'TEST 1: COMPUTER SCIENCE');
    pr_course_report('Computer Science');

    -- TEST 2: Named notation for English.
    DBMS_OUTPUT.PUT_LINE(CHR(10) || 'TEST 2: ENGLISH');
    pr_course_report(p_department => 'English');

    -- TEST 3: No argument, so display all departments.
    DBMS_OUTPUT.PUT_LINE(CHR(10) || 'TEST 3: ALL DEPARTMENTS');
    pr_course_report;
END;
/