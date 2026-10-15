
-- ===========================================
-- TASK A1: Students with Average Score of 85 or Above
-- Students: Isimbi Ghislaine, Hirwa Joshua | ID: 28036 , 28324
-- ===========================================
SELECT
    s.student_id,
    s.first_name || ' ' || s.last_name AS full_name,
    COUNT(e.score) AS graded_courses,
    ROUND(AVG(e.score), 1) AS average_score,
    MAX(e.score) AS highest_score,
    RANK() OVER (ORDER BY AVG(e.score) DESC) AS student_rank
FROM students s
JOIN enrollments e
    ON s.student_id = e.student_id
WHERE e.score IS NOT NULL
GROUP BY
    s.student_id,
    s.first_name,
    s.last_name
HAVING AVG(e.score) >= 85
ORDER BY student_rank;

-- ===========================================
-- TASK A2: Course Demand Analysis
-- Students: Isimbi Ghislaine, Hirwa Joshua | ID: 28036 , 28324
-- ===========================================
SET SERVEROUTPUT ON;

DECLARE
    v_course_code   COURSES.COURSE_CODE%TYPE;
    v_credits       COURSES.CREDITS%TYPE;
    v_max_students  COURSES.MAX_STUDENTS%TYPE;
    v_enrolled      NUMBER;
    v_fill_rate     NUMBER;
    v_demand        VARCHAR2(20);

    v_low_count     NUMBER := 0;
    v_moderate_count NUMBER := 0;
    v_high_count    NUMBER := 0;
BEGIN
    FOR v_course_id IN 101..115 LOOP

        SELECT course_code, credits, max_students
        INTO v_course_code, v_credits, v_max_students
        FROM courses
        WHERE course_id = v_course_id;

        SELECT COUNT(*)
        INTO v_enrolled
        FROM enrollments
        WHERE course_id = v_course_id;

        v_fill_rate := ROUND(
            (v_enrolled / v_max_students) * 100,
            1
        );

        CASE
            WHEN v_fill_rate < 20 THEN
                v_demand := 'Low Demand';
            WHEN v_fill_rate < 50 THEN
                v_demand := 'Moderate Demand';
            ELSE
                v_demand := 'High Demand';
        END CASE;

        IF v_demand = 'Low Demand' THEN
            v_low_count := v_low_count + 1;
        ELSIF v_demand = 'Moderate Demand' THEN
            v_moderate_count := v_moderate_count + 1;
        ELSE
            v_high_count := v_high_count + 1;
        END IF;

        DBMS_OUTPUT.PUT_LINE(
            'Course: ' || v_course_code ||
            ' | Credits: ' || v_credits ||
            ' | Enrolled: ' || v_enrolled ||
            ' | Fill Rate: ' || v_fill_rate || '%' ||
            ' | Demand: ' || v_demand
        );

    END LOOP;

    DBMS_OUTPUT.PUT_LINE(' ');
    DBMS_OUTPUT.PUT_LINE('===== DEMAND SUMMARY =====');
    DBMS_OUTPUT.PUT_LINE('Low Demand: ' || v_low_count);
    DBMS_OUTPUT.PUT_LINE('Moderate Demand: ' || v_moderate_count);
    DBMS_OUTPUT.PUT_LINE('High Demand: ' || v_high_count);
END;
/

-- ===========================================
-- TASK B1: SQL%ROWCOUNT and SQL%FOUND
-- Students: Isimbi Ghislaine, Hirwa Joshua | ID: 28036 , 28324
-- ===========================================

SET SERVEROUTPUT ON;

BEGIN
    UPDATE enrollments
    SET status = 'Completed'
    WHERE score IS NOT NULL
      AND course_id IN (
          SELECT course_id
          FROM courses
          WHERE department = 'Mathematics'
      );

    IF SQL%FOUND THEN
        DBMS_OUTPUT.PUT_LINE(
            SQL%ROWCOUNT || ' enrollment(s) marked as Completed'
        );
    ELSE
        DBMS_OUTPUT.PUT_LINE('No enrollments updated');
    END IF;

    ROLLBACK;

    DBMS_OUTPUT.PUT_LINE('Changes rolled back');
END;
/

-- ===========================================
-- TASK B2: SQL%NOTFOUND
-- Students: Isimbi Ghislaine, Hirwa Joshua | ID: 28036 , 28324
-- ===========================================

SET SERVEROUTPUT ON;

DECLARE
    v_student_id ENROLLMENTS.STUDENT_ID%TYPE := 1050;
    v_course_id  ENROLLMENTS.COURSE_ID%TYPE := 999;
BEGIN
    DELETE FROM enrollments
    WHERE student_id = v_student_id
      AND course_id = v_course_id;

    IF SQL%NOTFOUND THEN
        DBMS_OUTPUT.PUT_LINE(
            'No enrollment found for student ' || v_student_id ||
            ' in course ' || v_course_id
        );
    ELSE
        DBMS_OUTPUT.PUT_LINE('Enrollment removed');
    END IF;

    ROLLBACK;
END;
/

-- Second test: student 1050, course 105
DECLARE
    v_student_id ENROLLMENTS.STUDENT_ID%TYPE := 1050;
    v_course_id  ENROLLMENTS.COURSE_ID%TYPE := 105;
BEGIN
    DELETE FROM enrollments
    WHERE student_id = v_student_id
      AND course_id = v_course_id;

    IF SQL%NOTFOUND THEN
        DBMS_OUTPUT.PUT_LINE(
            'No enrollment found for student ' || v_student_id ||
            ' in course ' || v_course_id
        );
    ELSE
        DBMS_OUTPUT.PUT_LINE('Enrollment removed');
    END IF;

    ROLLBACK;
END;
/

-- ===========================================
-- TASK C1: Explicit Cursor with OPEN-FETCH-CLOSE
-- Students: Isimbi Ghislaine, Hirwa Joshua | ID: 28036 , 28324
-- ===========================================

SET SERVEROUTPUT ON;

DECLARE
    CURSOR c_cohort_students IS
        SELECT
            student_id,
            first_name || ' ' || last_name AS full_name,
            email,
            gpa
        FROM students
        WHERE enrollment_date = DATE '2024-09-01'
        ORDER BY gpa DESC;

    v_student c_cohort_students%ROWTYPE;
    v_count   NUMBER := 0;
    v_gpa_sum NUMBER := 0;
BEGIN
    OPEN c_cohort_students;

    LOOP
        FETCH c_cohort_students INTO v_student;
        EXIT WHEN c_cohort_students%NOTFOUND;

        v_count := v_count + 1;
        v_gpa_sum := v_gpa_sum + NVL(v_student.gpa, 0);

        DBMS_OUTPUT.PUT_LINE(
            v_count || '. ' || v_student.full_name ||
            ' (' || v_student.student_id || ') | ' ||
            v_student.email || ' | GPA ' ||
            NVL(TO_CHAR(ROUND(v_student.gpa, 1)), 'N/A')
        );
    END LOOP;

    CLOSE c_cohort_students;

    DBMS_OUTPUT.PUT_LINE(' ');
    DBMS_OUTPUT.PUT_LINE('Total students: ' || v_count);

    IF v_count > 0 THEN
        DBMS_OUTPUT.PUT_LINE(
            'Cohort average GPA: ' ||
            ROUND(v_gpa_sum / v_count, 2)
        );
    ELSE
        DBMS_OUTPUT.PUT_LINE('Cohort average GPA: N/A');
    END IF;

EXCEPTION
    WHEN OTHERS THEN
        IF c_cohort_students%ISOPEN THEN
            CLOSE c_cohort_students;
        END IF;
        RAISE;
END;
/

-- ===========================================
-- TASK C2: Explicit Cursor Attributes
-- Students: Isimbi Ghislaine, Hirwa Joshua | ID: 28036 , 28324
-- ===========================================

SET SERVEROUTPUT ON;

DECLARE
    CURSOR c_top_employees IS
        SELECT employee_id, first_name, last_name, salary
        FROM employees
        ORDER BY salary DESC;

    v_employee c_top_employees%ROWTYPE;
BEGIN
    -- Check cursor before opening
    IF c_top_employees%ISOPEN THEN
        DBMS_OUTPUT.PUT_LINE('Cursor open before OPEN: TRUE');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Cursor open before OPEN: FALSE');
    END IF;

    -- Open cursor
    OPEN c_top_employees;

    -- Check cursor after opening
    IF c_top_employees%ISOPEN THEN
        DBMS_OUTPUT.PUT_LINE('Cursor open after OPEN: TRUE');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Cursor open after OPEN: FALSE');
    END IF;

    -- Fetch and display only five employees
    LOOP
        EXIT WHEN c_top_employees%ROWCOUNT >= 5;

        FETCH c_top_employees INTO v_employee;

        EXIT WHEN c_top_employees%NOTFOUND;

        DBMS_OUTPUT.PUT_LINE(
            c_top_employees%ROWCOUNT || '. ' ||
            v_employee.first_name || ' ' ||
            v_employee.last_name ||
            ' | Salary: ' || TO_CHAR(v_employee.salary)
        );
    END LOOP;

    DBMS_OUTPUT.PUT_LINE(
        'Rows fetched: ' || c_top_employees%ROWCOUNT
    );

    -- Close cursor
    CLOSE c_top_employees;

    -- Check cursor after closing
    IF c_top_employees%ISOPEN THEN
        DBMS_OUTPUT.PUT_LINE('Cursor open after CLOSE: TRUE');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Cursor open after CLOSE: FALSE');
    END IF;

EXCEPTION
    WHEN OTHERS THEN
        IF c_top_employees%ISOPEN THEN
            CLOSE c_top_employees;
        END IF;

        RAISE;
END;
/



-- ===========================================
-- TASK D1: Course Roster Using a Parameterized Cursor
-- Students: Isimbi Ghislaine, Hirwa Joshua | ID: 28036 , 28324
-- ===========================================

SET SERVEROUTPUT ON;

DECLARE
    CURSOR c_course_roster (p_course_id COURSES.COURSE_ID%TYPE) IS
        SELECT
            s.first_name || ' ' || s.last_name AS full_name,
            e.score,
            e.grade
        FROM enrollments e
        JOIN students s
            ON s.student_id = e.student_id
        WHERE e.course_id = p_course_id
        ORDER BY e.score DESC NULLS LAST;

    v_course_name COURSES.COURSE_NAME%TYPE;
    v_student_count NUMBER;
    v_graded_count NUMBER;
    v_score_total NUMBER;
    v_course_id COURSES.COURSE_ID%TYPE;
BEGIN
    FOR c IN (
        SELECT course_id, course_name
        FROM courses
        WHERE course_id IN (101, 103, 110)
        ORDER BY course_id
    ) LOOP
        v_course_id := c.course_id;
        v_course_name := c.course_name;
        v_student_count := 0;
        v_graded_count := 0;
        v_score_total := 0;

        DBMS_OUTPUT.PUT_LINE(' ');
        DBMS_OUTPUT.PUT_LINE(
            '===== Course ' || v_course_id || ': ' ||
            v_course_name || ' ====='
        );

        FOR r IN c_course_roster(v_course_id) LOOP
            v_student_count := v_student_count + 1;

            IF r.score IS NOT NULL THEN
                v_graded_count := v_graded_count + 1;
                v_score_total := v_score_total + r.score;
            END IF;

            DBMS_OUTPUT.PUT_LINE(
                r.full_name || ' | Score: ' ||
                NVL(TO_CHAR(r.score), 'Not graded') ||
                ' | Grade: ' || NVL(r.grade, 'Not graded')
            );
        END LOOP;

        IF v_student_count = 0 THEN
            DBMS_OUTPUT.PUT_LINE('No students enrolled');
        ELSE
            DBMS_OUTPUT.PUT_LINE(
                'Number of students: ' || v_student_count
            );
            DBMS_OUTPUT.PUT_LINE(
                'Number graded: ' || v_graded_count
            );

            IF v_graded_count > 0 THEN
                DBMS_OUTPUT.PUT_LINE(
                    'Average graded score: ' ||
                    ROUND(v_score_total / v_graded_count, 2)
                );
            ELSE
                DBMS_OUTPUT.PUT_LINE(
                    'Average graded score: N/A'
                );
            END IF;
        END IF;
    END LOOP;
END;
/

-- ===========================================
-- TASK D2: Staff Above Their Department Average
-- Students: Isimbi Ghislaine, Hirwa Joshua | ID: 28036 , 28324
-- ===========================================

SET SERVEROUTPUT ON;

DECLARE
    CURSOR c_departments IS
        SELECT department_id, department_name
        FROM departments
        ORDER BY department_id;

    CURSOR c_above_average (
        p_department employees.department%TYPE,
        p_min_salary employees.salary%TYPE
    ) IS
        SELECT employee_id, first_name, last_name, salary
        FROM employees
        WHERE department = p_department
          AND salary > p_min_salary
        ORDER BY salary DESC;

    v_average_salary employees.salary%TYPE;
    v_staff_count    NUMBER;
    v_total_listed   NUMBER := 0;
BEGIN
    FOR d IN c_departments LOOP
        DBMS_OUTPUT.PUT_LINE(CHR(10) ||
            '===== Department: ' || d.department_name ||
            ' (' || d.department_id || ') =====');

        SELECT AVG(salary), COUNT(*)
        INTO v_average_salary, v_staff_count
        FROM employees
        WHERE department = d.department_name;

        IF v_staff_count = 0 THEN
            DBMS_OUTPUT.PUT_LINE('No staff in this department');
        ELSE
            DBMS_OUTPUT.PUT_LINE(
                'Average salary: ' ||
                ROUND(v_average_salary, 2)
            );

            FOR e IN c_above_average(
                d.department_name,
                v_average_salary
            ) LOOP
                DBMS_OUTPUT.PUT_LINE(
                    e.first_name || ' ' || e.last_name ||
                    ' | Salary: ' || TO_CHAR(e.salary) ||
                    ' | Above average by: ' ||
                    TO_CHAR(
                        ROUND(e.salary - v_average_salary, 2)
                    )
                );

                v_total_listed := v_total_listed + 1;
            END LOOP;
        END IF;
    END LOOP;

    DBMS_OUTPUT.PUT_LINE(CHR(10) ||
        'Total employees listed across all departments: ' ||
        v_total_listed);
END;
/

-- =========================================================
-- TASK E1: One Cursor, Three Reports
-- Students: Isimbi Ghislaine, Hirwa Joshua | ID: 28036 , 28324
-- =========================================================

SET SERVEROUTPUT ON;

DECLARE
    v_cursor SYS_REFCURSOR;
    v_report VARCHAR2(20) := 'HONOURS';

    v_student_id STUDENTS.STUDENT_ID%TYPE;
    v_first_name STUDENTS.FIRST_NAME%TYPE;
    v_last_name STUDENTS.LAST_NAME%TYPE;
    v_gpa STUDENTS.GPA%TYPE;
    v_enrollment_date STUDENTS.ENROLLMENT_DATE%TYPE;

    v_row_count NUMBER := 0;
BEGIN
    IF v_report = 'HONOURS' THEN
        OPEN v_cursor FOR
            SELECT student_id, first_name, last_name,
                   gpa, enrollment_date
            FROM students
            WHERE gpa >= 3.7
            ORDER BY gpa DESC;

    ELSIF v_report = 'PROBATION' THEN
        OPEN v_cursor FOR
            SELECT student_id, first_name, last_name,
                   gpa, enrollment_date
            FROM students
            WHERE gpa < 3.0
            ORDER BY gpa ASC;

    ELSIF v_report = 'NEW_INTAKE' THEN
        OPEN v_cursor FOR
            SELECT student_id, first_name, last_name,
                   gpa, enrollment_date
            FROM students
            WHERE enrollment_date >= DATE '2024-09-01'
            ORDER BY enrollment_date DESC;

    ELSE
        DBMS_OUTPUT.PUT_LINE('Unknown report type');
    END IF;

    IF v_report IN ('HONOURS', 'PROBATION', 'NEW_INTAKE') THEN
        LOOP
            FETCH v_cursor INTO
                v_student_id,
                v_first_name,
                v_last_name,
                v_gpa,
                v_enrollment_date;

            EXIT WHEN v_cursor%NOTFOUND;

            v_row_count := v_row_count + 1;

            DBMS_OUTPUT.PUT_LINE(
                v_student_id || ' | ' ||
                v_first_name || ' ' || v_last_name ||
                ' | GPA: ' || NVL(TO_CHAR(v_gpa), 'N/A') ||
                ' | Enrollment Date: ' ||
                NVL(TO_CHAR(v_enrollment_date, 'YYYY-MM-DD'), 'N/A')
            );
        END LOOP;

        DBMS_OUTPUT.PUT_LINE('Total rows: ' || v_cursor%ROWCOUNT);

        CLOSE v_cursor;
    END IF;

EXCEPTION
    WHEN OTHERS THEN
        IF v_cursor%ISOPEN THEN
            CLOSE v_cursor;
        END IF;

        RAISE;
END;
/

-- =========================================================
-- TASK F1: Score Curve for Introduction to Programming
-- Students: Isimbi Ghislaine, Hirwa Joshua | ID: 28036 , 28324
-- =========================================================

SET SERVEROUTPUT ON;

DECLARE
    CURSOR c_score_curve IS
        SELECT student_id, score, grade
        FROM enrollments
        WHERE course_id = 101
          AND score IS NOT NULL
          AND score < 80
        FOR UPDATE OF score, grade;

    v_new_score enrollments.score%TYPE;
    v_new_grade enrollments.grade%TYPE;
    v_count NUMBER := 0;

BEGIN
    FOR rec IN c_score_curve LOOP
        v_new_score := LEAST(rec.score + 3, 100);

        v_new_grade :=
            CASE
                WHEN v_new_score >= 90 THEN 'A'
                WHEN v_new_score >= 80 THEN 'B'
                WHEN v_new_score >= 70 THEN 'C'
                WHEN v_new_score >= 60 THEN 'D'
                ELSE 'F'
            END;

        UPDATE enrollments
        SET score = v_new_score,
            grade = v_new_grade
        WHERE CURRENT OF c_score_curve;

        v_count := v_count + 1;

        DBMS_OUTPUT.PUT_LINE(
            'Student ' || rec.student_id || ': ' ||
            rec.score || ' (' || rec.grade || ') -> ' ||
            v_new_score || ' (' || v_new_grade || ')'
        );
    END LOOP;

    DBMS_OUTPUT.PUT_LINE(
        'Total enrollments curved: ' || v_count
    );

    -- ROLLBACK restores the original scores and grades.
    -- COMMIT would make the changes permanent instead.
    ROLLBACK;

    DBMS_OUTPUT.PUT_LINE('Changes rolled back');

EXCEPTION
    WHEN OTHERS THEN
        -- Release the row locks and undo changes if an error occurs.
        ROLLBACK;
        RAISE;
END;
/

-- =========================================================
-- TASK G1: Computer Science Course Performance Report
-- Students: Isimbi Ghislaine, Hirwa Joshua | ID: 28036 , 28324
-- =========================================================

SET SERVEROUTPUT ON;

DECLARE
    CURSOR c_cs_courses IS
        SELECT course_id, course_code, course_name,
               instructor, max_students
        FROM courses
        WHERE UPPER(department) = 'COMPUTER SCIENCE'
        ORDER BY course_code;

    CURSOR c_course_students(p_course_id courses.course_id%TYPE) IS
        SELECT e.student_id, s.first_name, s.last_name, e.score
        FROM enrollments e
        JOIN students s ON s.student_id = e.student_id
        WHERE e.course_id = p_course_id
        ORDER BY e.student_id;

    v_course c_cs_courses%ROWTYPE;
    v_enrolled NUMBER;
    v_graded NUMBER;
    v_below_average NUMBER;
    v_total_below NUMBER := 0;
    v_courses_processed NUMBER := 0;

    v_score_sum NUMBER;
    v_average NUMBER;
    v_min_score NUMBER;
    v_max_score NUMBER;
    v_course_label VARCHAR2(30);

    v_highest_average NUMBER := -1;
    v_highest_course VARCHAR2(100) := 'None';

BEGIN
    OPEN c_cs_courses;

    LOOP
        FETCH c_cs_courses INTO v_course;
        EXIT WHEN c_cs_courses%NOTFOUND;

        v_courses_processed := v_courses_processed + 1;
        v_enrolled := 0;
        v_graded := 0;
        v_below_average := 0;
        v_score_sum := 0;
        v_min_score := NULL;
        v_max_score := NULL;

        -- First pass: calculate course statistics.
        FOR r IN c_course_students(v_course.course_id) LOOP
            v_enrolled := v_enrolled + 1;

            IF r.score IS NOT NULL THEN
                v_graded := v_graded + 1;
                v_score_sum := v_score_sum + r.score;

                IF v_min_score IS NULL OR r.score < v_min_score THEN
                    v_min_score := r.score;
                END IF;

                IF v_max_score IS NULL OR r.score > v_max_score THEN
                    v_max_score := r.score;
                END IF;
            END IF;
        END LOOP;

        IF v_graded > 0 THEN
            v_average := v_score_sum / v_graded;

            v_course_label :=
                CASE
                    WHEN v_average >= 85 THEN 'Strong'
                    WHEN v_average >= 75 THEN 'Satisfactory'
                    ELSE 'Needs Attention'
                END;

            IF v_average > v_highest_average THEN
                v_highest_average := v_average;
                v_highest_course := v_course.course_code;
            END IF;
        ELSE
            v_average := NULL;
            v_course_label := 'No results yet';
        END IF;

        DBMS_OUTPUT.PUT_LINE('======================================');
        DBMS_OUTPUT.PUT_LINE(
            'Course: ' || v_course.course_code || ' - ' ||
            v_course.course_name
        );
        DBMS_OUTPUT.PUT_LINE('Instructor: ' || v_course.instructor);
        DBMS_OUTPUT.PUT_LINE(
            'Enrolled: ' || v_enrolled || ' / ' ||
            v_course.max_students
        );
        DBMS_OUTPUT.PUT_LINE('Number graded: ' || v_graded);
        DBMS_OUTPUT.PUT_LINE(
            'Minimum score: ' || NVL(TO_CHAR(v_min_score), 'N/A')
        );
        DBMS_OUTPUT.PUT_LINE(
            'Maximum score: ' || NVL(TO_CHAR(v_max_score), 'N/A')
        );
        DBMS_OUTPUT.PUT_LINE(
            'Average score: ' ||
            NVL(TO_CHAR(ROUND(v_average, 2)), 'N/A')
        );
        DBMS_OUTPUT.PUT_LINE('Performance: ' || v_course_label);

        IF v_graded > 0 THEN
            DBMS_OUTPUT.PUT_LINE('Students below course average:');

            -- Second pass: list students below the calculated average.
            FOR r IN c_course_students(v_course.course_id) LOOP
                IF r.score IS NOT NULL AND r.score < v_average THEN
                    DBMS_OUTPUT.PUT_LINE(
                        '  ' || r.first_name || ' ' || r.last_name ||
                        ' (ID: ' || r.student_id ||
                        ', Score: ' || r.score || ')'
                    );

                    v_below_average := v_below_average + 1;
                    v_total_below := v_total_below + 1;
                END IF;
            END LOOP;

            IF v_below_average = 0 THEN
                DBMS_OUTPUT.PUT_LINE('  None');
            END IF;
        ELSE
            DBMS_OUTPUT.PUT_LINE('No graded scores to compare.');
        END IF;
    END LOOP;

    CLOSE c_cs_courses;

    DBMS_OUTPUT.PUT_LINE('========== FINAL SUMMARY ==========');
    DBMS_OUTPUT.PUT_LINE(
        'Courses processed: ' || v_courses_processed
    );
    DBMS_OUTPUT.PUT_LINE(
        'Course with highest average: ' || v_highest_course
    );

    IF v_highest_average >= 0 THEN
        DBMS_OUTPUT.PUT_LINE(
            'Highest average score: ' || ROUND(v_highest_average, 2)
        );
    ELSE
        DBMS_OUTPUT.PUT_LINE('Highest average score: N/A');
    END IF;

    DBMS_OUTPUT.PUT_LINE(
        'Total below-average students found: ' || v_total_below
    );

EXCEPTION
    WHEN OTHERS THEN
        IF c_cs_courses%ISOPEN THEN
            CLOSE c_cs_courses;
        END IF;

        RAISE;
END;
/
