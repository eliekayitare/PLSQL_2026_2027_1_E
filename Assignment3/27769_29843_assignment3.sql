Section A: Recap of Previous Chapters 




A1: 

-- ===========================================
-- TASK A1: Student Performance Ranking
-- Student 1: Umuhoza Chanisse | ID: 27769
-- Student 2: CYOMORO Bruce | ID: 29843
-- ===========================================

WITH student_performance AS (
    SELECT
        s.student_id,
        s.first_name || ' ' || s.last_name AS full_name,
        COUNT(e.score) AS graded_courses,
        ROUND(AVG(e.score), 1) AS average_score,
        MAX(e.score) AS highest_score
    FROM students s
    JOIN enrollments e
        ON s.student_id = e.student_id
    WHERE e.score IS NOT NULL
    GROUP BY
        s.student_id,
        s.first_name,
        s.last_name
)
SELECT
    full_name,
    graded_courses,
    average_score,
    highest_score,
    RANK() OVER (ORDER BY average_score DESC) AS student_rank
FROM student_performance
WHERE average_score >= 85
ORDER BY student_rank;



A2:

-- ===========================================
-- TASK A2: Course Demand Analysis
-- Student 1: Umuhoza Chanisse | ID: 27769
-- Student 2: CYOMORO Bruce | ID: 29843
-- ===========================================

SET SERVEROUTPUT ON;

DECLARE
    v_course_id       COURSES.course_id%TYPE;
    v_course_code     COURSES.course_code%TYPE;
    v_credits         COURSES.credits%TYPE;
    v_max_students    COURSES.max_students%TYPE;
    v_enrolled_count  NUMBER;
    v_fill_rate       NUMBER(5,1);
    v_demand_label    VARCHAR2(20);

    v_low_count       NUMBER := 0;
    v_moderate_count  NUMBER := 0;
    v_high_count      NUMBER := 0;

BEGIN
    FOR v_course_id IN 101..115 LOOP

        SELECT
            c.course_code,
            c.credits,
            c.max_students,
            (SELECT COUNT(*)
             FROM enrollments e
             WHERE e.course_id = c.course_id)
        INTO
            v_course_code,
            v_credits,
            v_max_students,
            v_enrolled_count
        FROM courses c
        WHERE c.course_id = v_course_id;

        v_fill_rate := ROUND(
            (v_enrolled_count / v_max_students) * 100,
            1
        );

        CASE
            WHEN v_fill_rate < 20 THEN
                v_demand_label := 'Low Demand';
            WHEN v_fill_rate < 50 THEN
                v_demand_label := 'Moderate Demand';
            ELSE
                v_demand_label := 'High Demand';
        END CASE;

        IF v_demand_label = 'Low Demand' THEN
            v_low_count := v_low_count + 1;
        ELSIF v_demand_label = 'Moderate Demand' THEN
            v_moderate_count := v_moderate_count + 1;
        ELSE
            v_high_count := v_high_count + 1;
        END IF;

        DBMS_OUTPUT.PUT_LINE(
            'Course: ' || v_course_code ||
            ' | Credits: ' || v_credits ||
            ' | Enrolled: ' || v_enrolled_count ||
            ' | Fill Rate: ' ||
            TO_CHAR(v_fill_rate, '990.0') || '%' ||
            ' | Demand: ' || v_demand_label
        );

    END LOOP;

    DBMS_OUTPUT.PUT_LINE(' ');
    DBMS_OUTPUT.PUT_LINE('===== COURSE DEMAND SUMMARY =====');
    DBMS_OUTPUT.PUT_LINE('Low Demand: ' || v_low_count);
    DBMS_OUTPUT.PUT_LINE('Moderate Demand: ' || v_moderate_count);
    DBMS_OUTPUT.PUT_LINE('High Demand: ' || v_high_count);
    DBMS_OUTPUT.PUT_LINE(
        'Total Courses: ' ||
        (v_low_count + v_moderate_count + v_high_count)
    );

END;
/



Section B: Implicit Cursors




B1:

-- ===========================================
-- TASK B1: SQL%ROWCOUNT and SQL%FOUND
-- Student 1: Umuhoza Chanisse | ID: 27769
-- Student 2: CYOMORO Bruce | ID: 29843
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



B2:

-- ===========================================
-- TASK B2: SQL%NOTFOUND
-- Student 1: Umuhoza Chanisse | ID: 27769
-- Student 2: CYOMORO Bruce | ID: 29843
-- ===========================================

SET SERVEROUTPUT ON;

DECLARE
    v_student_id ENROLLMENTS.student_id%TYPE;
    v_course_id  ENROLLMENTS.course_id%TYPE;
BEGIN
    -- Test 1: Student 1050, Course 999
    v_student_id := 1050;
    v_course_id  := 999;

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

    
    v_student_id := 1050;
    v_course_id  := 105;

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




Section C: Explicit Cursors and Cursor Attributes




C1:


-- ===========================================
-- TASK C1: OPEN, FETCH, CLOSE with %ROWTYPE
-- Student 1: Umuhoza Chanisse | ID: 27769
-- Student 2: CYOMORO Bruce | ID: 29843
-- ===========================================

SET SERVEROUTPUT ON;

DECLARE
    CURSOR cohort_cursor IS
        SELECT
            student_id,
            first_name || ' ' || last_name AS full_name,
            email,
            gpa
        FROM students
        WHERE enrollment_date = DATE '2024-09-01'
        ORDER BY gpa DESC;

    v_student cohort_cursor%ROWTYPE;
    v_count   NUMBER := 0;
    v_gpa_sum NUMBER := 0;
    v_avg_gpa NUMBER;

BEGIN
    OPEN cohort_cursor;

    LOOP
        FETCH cohort_cursor INTO v_student;
        EXIT WHEN cohort_cursor%NOTFOUND;

        v_count := v_count + 1;

       
        IF v_student.gpa IS NOT NULL THEN
            v_gpa_sum := v_gpa_sum + v_student.gpa;
        END IF;

        DBMS_OUTPUT.PUT_LINE(
            v_count || '. ' ||
            v_student.full_name || ' (' ||
            v_student.student_id || ') | ' ||
            v_student.email || ' | GPA ' ||
            TO_CHAR(v_student.gpa, 'FM990.0')
        );
    END LOOP;

    CLOSE cohort_cursor;

    DBMS_OUTPUT.PUT_LINE(' ');
    DBMS_OUTPUT.PUT_LINE('Total students: ' || v_count);

    IF v_count > 0 THEN
        v_avg_gpa := ROUND(v_gpa_sum / v_count, 1);

        DBMS_OUTPUT.PUT_LINE(
            'Cohort average GPA: ' ||
            TO_CHAR(v_avg_gpa, 'FM990.0')
        );
    ELSE
        DBMS_OUTPUT.PUT_LINE(
            'Cohort average GPA: N/A (no students found)'
        );
    END IF;
END;
/



C2:


-- ===========================================
-- TASK C2: Cursor Attributes
-- Student 1: Umuhoza Chanisse | ID: 27769
-- Student 2: CYOMORO Bruce | ID: 29843
-- ===========================================

SET SERVEROUTPUT ON;

DECLARE
    CURSOR employee_cursor IS
        SELECT employee_id, first_name, last_name, salary
        FROM employees
        ORDER BY salary DESC;

    v_employee employee_cursor%ROWTYPE;

BEGIN
    
    IF employee_cursor%ISOPEN THEN
        DBMS_OUTPUT.PUT_LINE('Cursor before OPEN: OPEN');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Cursor before OPEN: CLOSED');
    END IF;

    OPEN employee_cursor;

    
    IF employee_cursor%ISOPEN THEN
        DBMS_OUTPUT.PUT_LINE('Cursor after OPEN: OPEN');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Cursor after OPEN: CLOSED');
    END IF;

    LOOP
        FETCH employee_cursor INTO v_employee;

        EXIT WHEN employee_cursor%NOTFOUND
              OR employee_cursor%ROWCOUNT > 5;

        DBMS_OUTPUT.PUT_LINE(
            employee_cursor%ROWCOUNT || '. ' ||
            v_employee.first_name || ' ' ||
            v_employee.last_name ||
            ' | Employee ID: ' || v_employee.employee_id ||
            ' | Salary: ' || v_employee.salary
        );
    END LOOP;

    DBMS_OUTPUT.PUT_LINE(
        'Rows fetched: ' || employee_cursor%ROWCOUNT
    );

    
    CLOSE employee_cursor;

    
    IF employee_cursor%ISOPEN THEN
        DBMS_OUTPUT.PUT_LINE('Cursor after CLOSE: OPEN');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Cursor after CLOSE: CLOSED');
    END IF;
END;
/




Section D: Cursor FOR Loops and Cursors with Parameters




D1:


-- ===========================================
-- TASK D1: Course Roster
-- Student 1: Umuhoza Chanisse | ID: 27769
-- Student 2: CYOMORO Bruce | ID: 29843
-- ===========================================

SET SERVEROUTPUT ON;

DECLARE
    CURSOR roster_cursor (p_course_id COURSES.course_id%TYPE) IS
        SELECT
            s.first_name || ' ' || s.last_name AS full_name,
            e.score,
            e.grade
        FROM enrollments e
        JOIN students s
            ON s.student_id = e.student_id
        WHERE e.course_id = p_course_id
        ORDER BY e.score DESC NULLS LAST;

    v_course_name COURSES.course_name%TYPE;
    v_student_count NUMBER;
    v_graded_count  NUMBER;
    v_score_sum     NUMBER;
    v_average_score NUMBER;

BEGIN
    FOR course_rec IN (
        SELECT course_id, course_name
        FROM courses
        WHERE course_id IN (101, 103, 110)
        ORDER BY course_id
    ) LOOP

        v_course_name := course_rec.course_name;
        v_student_count := 0;
        v_graded_count := 0;
        v_score_sum := 0;

        DBMS_OUTPUT.PUT_LINE(' ');
        DBMS_OUTPUT.PUT_LINE(
            '===== Course: ' || v_course_name ||
            ' (ID: ' || course_rec.course_id || ') ====='
        );

        FOR student_rec IN roster_cursor(course_rec.course_id) LOOP
            v_student_count := v_student_count + 1;

            IF student_rec.score IS NOT NULL THEN
                v_graded_count := v_graded_count + 1;
                v_score_sum := v_score_sum + student_rec.score;
            END IF;

            DBMS_OUTPUT.PUT_LINE(
                student_rec.full_name ||
                ' | Score: ' ||
                CASE
                    WHEN student_rec.score IS NULL THEN 'Not graded'
                    ELSE TO_CHAR(student_rec.score, 'FM990.0')
                END ||
                ' | Grade: ' ||
                NVL(student_rec.grade, 'Not graded')
            );
        END LOOP;

        IF v_student_count = 0 THEN
            DBMS_OUTPUT.PUT_LINE('No students enrolled');
        ELSE
            DBMS_OUTPUT.PUT_LINE('Number of students: ' || v_student_count);
            DBMS_OUTPUT.PUT_LINE('Number graded: ' || v_graded_count);

            IF v_graded_count > 0 THEN
                v_average_score := ROUND(v_score_sum / v_graded_count, 1);
                DBMS_OUTPUT.PUT_LINE(
                    'Average graded score: ' ||
                    TO_CHAR(v_average_score, 'FM990.0')
                );
            ELSE
                DBMS_OUTPUT.PUT_LINE('Average graded score: N/A');
            END IF;
        END IF;

    END LOOP;
END;
/



D2:


-- ===========================================
-- TASK D2: Staff Above Their Department Average
-- Student 1: Umuhoza Chanisse | ID: 27769
-- Student 2: CYOMORO Bruce | ID: 29843
-- ===========================================

SET SERVEROUTPUT ON;

DECLARE
    CURSOR staff_cursor (
        p_department DEPARTMENTS.department_name%TYPE,
        p_min_salary NUMBER
    ) IS
        SELECT employee_id, first_name, last_name, salary
        FROM employees
        WHERE department = p_department
          AND salary > p_min_salary
        ORDER BY salary DESC;

    v_avg_salary       NUMBER;
    v_total_listed     NUMBER := 0;
    v_staff_count      NUMBER;
    v_above_count      NUMBER;

BEGIN
    
    FOR dept_rec IN (
        SELECT department_id, department_name
        FROM departments
        ORDER BY department_id
    ) LOOP

        
        SELECT AVG(salary), COUNT(*)
        INTO v_avg_salary, v_staff_count
        FROM employees
        WHERE department = dept_rec.department_name;

        DBMS_OUTPUT.PUT_LINE(' ');
        DBMS_OUTPUT.PUT_LINE(
            '===== Department: ' || dept_rec.department_name ||
            ' (ID: ' || dept_rec.department_id || ') ====='
        );

        IF v_staff_count = 0 THEN
            DBMS_OUTPUT.PUT_LINE('No staff in this department');
        ELSE
            v_above_count := 0;

            FOR emp_rec IN staff_cursor(
                dept_rec.department_name,
                v_avg_salary
            ) LOOP
                v_above_count := v_above_count + 1;
                v_total_listed := v_total_listed + 1;

                DBMS_OUTPUT.PUT_LINE(
                    emp_rec.first_name || ' ' || emp_rec.last_name ||
                    ' | Salary: ' ||
                    TO_CHAR(emp_rec.salary, 'FM999999990.00') ||
                    ' | Above average by: ' ||
                    TO_CHAR(
                        emp_rec.salary - v_avg_salary,
                        'FM999999990.00'
                    )
                );
            END LOOP;

            IF v_above_count = 0 THEN
                DBMS_OUTPUT.PUT_LINE(
                    'No employees earn above the department average'
                );
            END IF;

            DBMS_OUTPUT.PUT_LINE(
                'Department average salary: ' ||
                TO_CHAR(v_avg_salary, 'FM999999990.00')
            );
        END IF;
    END LOOP;

    DBMS_OUTPUT.PUT_LINE(' ');
    DBMS_OUTPUT.PUT_LINE(
        'Total employees listed across all departments: ' ||
        v_total_listed
    );
END;
/




Section E: Cursor Variables




E1:

-- ===========================================
-- TASK E1: One Cursor, Three Reports
-- Student 1: Umuhoza Chanisse | ID: 27769
-- Student 2: CYOMORO Bruce | ID: 29843
-- ===========================================

SET SERVEROUTPUT ON;

DECLARE
    v_cursor SYS_REFCURSOR;
    v_report VARCHAR2(20) := 'HONOURS';

    v_student_id       STUDENTS.student_id%TYPE;
    v_full_name        VARCHAR2(101);
    v_gpa              STUDENTS.gpa%TYPE;
    v_enrollment_date  STUDENTS.enrollment_date%TYPE;
    v_row_count        NUMBER := 0;

BEGIN
    IF v_report = 'HONOURS' THEN

        OPEN v_cursor FOR
            SELECT student_id,
                   first_name || ' ' || last_name AS full_name,
                   gpa,
                   enrollment_date
            FROM students
            WHERE gpa >= 3.7
            ORDER BY gpa DESC;

    ELSIF v_report = 'PROBATION' THEN

        OPEN v_cursor FOR
            SELECT student_id,
                   first_name || ' ' || last_name AS full_name,
                   gpa,
                   enrollment_date
            FROM students
            WHERE gpa < 3.0
            ORDER BY gpa ASC;

    ELSIF v_report = 'NEW_INTAKE' THEN

        OPEN v_cursor FOR
            SELECT student_id,
                   first_name || ' ' || last_name AS full_name,
                   gpa,
                   enrollment_date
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
                v_full_name,
                v_gpa,
                v_enrollment_date;

            EXIT WHEN v_cursor%NOTFOUND;

            v_row_count := v_row_count + 1;

            DBMS_OUTPUT.PUT_LINE(
                v_student_id || ' | ' ||
                v_full_name || ' | GPA: ' ||
                NVL(TO_CHAR(v_gpa, 'FM990.0'), 'N/A') ||
                ' | Enrolled: ' ||
                TO_CHAR(v_enrollment_date, 'YYYY-MM-DD')
            );
        END LOOP;

        DBMS_OUTPUT.PUT_LINE(
            'Total rows: ' || v_cursor%ROWCOUNT
        );

        CLOSE v_cursor;
    END IF;
END;
/




Section F: FOR UPDATE and WHERE CURRENT OF




F1:


-- ===========================================
-- TASK F1: Score Curve for Introduction to Programming
-- Student 1: Umuhoza Chanisse | ID: 27769
-- Student 2: CYOMORO Bruce | ID: 29843
-- ===========================================

SET SERVEROUTPUT ON;

DECLARE
    CURSOR score_cursor IS
        SELECT student_id, score, grade
        FROM enrollments
        WHERE course_id = 101
          AND score IS NOT NULL
          AND score < 80
        FOR UPDATE OF score, grade;

    v_new_score NUMBER;
    v_old_grade VARCHAR2(2);
    v_new_grade VARCHAR2(2);
    v_count     NUMBER := 0;

BEGIN
    FOR rec IN score_cursor LOOP

        
        v_old_grade :=
            CASE
                WHEN rec.score >= 90 THEN 'A'
                WHEN rec.score >= 80 THEN 'B'
                WHEN rec.score >= 70 THEN 'C'
                WHEN rec.score >= 60 THEN 'D'
                ELSE 'F'
            END;

        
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
        WHERE CURRENT OF score_cursor;

        
        DBMS_OUTPUT.PUT_LINE(
            'Student ' || rec.student_id || ': ' ||
            TO_CHAR(rec.score, 'FM990.0') ||
            ' (' || v_old_grade || ') -> ' ||
            TO_CHAR(v_new_score, 'FM990.0') ||
            ' (' || v_new_grade || ')'
        );

        v_count := v_count + 1;
    END LOOP;

    
    DBMS_OUTPUT.PUT_LINE(
        'Total enrollments curved: ' || v_count
    );

    
    ROLLBACK;

    DBMS_OUTPUT.PUT_LINE('Changes rolled back.');

END;
/




Section G: Combined Challenge 




G1:


-- ===========================================
-- TASK G1: Computer Science Course Performance Report
-- Student 1: Umuhoza Chanisse | ID: 27769
-- Student 2: CYOMORO Bruce | ID: 29843
-- ===========================================

SET SERVEROUTPUT ON;

DECLARE
    
    CURSOR cs_courses IS
        SELECT course_id,
               course_code,
               course_name,
               instructor,
               max_students
        FROM courses
        WHERE UPPER(department) = 'COMPUTER SCIENCE'
        ORDER BY course_code;

    v_course cs_courses%ROWTYPE;

    
    CURSOR enrollment_cursor (
        p_course_id courses.course_id%TYPE
    ) IS
        SELECT e.student_id,
               s.first_name,
               s.last_name,
               e.score
        FROM enrollments e
        JOIN students s
          ON s.student_id = e.student_id
        WHERE e.course_id = p_course_id;

    v_enrolled_count   NUMBER;
    v_graded_count     NUMBER;
    v_score_sum        NUMBER;
    v_min_score        NUMBER;
    v_max_score        NUMBER;
    v_avg_score        NUMBER;
    v_performance      VARCHAR2(30);

    v_courses_processed NUMBER := 0;
    v_below_avg_total   NUMBER := 0;
    v_highest_avg       NUMBER := -1;
    v_highest_course    VARCHAR2(200) := 'None';

BEGIN
    DBMS_OUTPUT.PUT_LINE(
        'COMPUTER SCIENCE COURSE PERFORMANCE REPORT'
    );
    DBMS_OUTPUT.PUT_LINE(
        '=========================================='
    );

    
    OPEN cs_courses;

    LOOP
        FETCH cs_courses INTO v_course;
        EXIT WHEN cs_courses%NOTFOUND;

        v_courses_processed := v_courses_processed + 1;

        
        v_enrolled_count := 0;
        v_graded_count := 0;
        v_score_sum := 0;
        v_min_score := NULL;
        v_max_score := NULL;
        v_avg_score := NULL;

        
        FOR enr IN enrollment_cursor(v_course.course_id) LOOP
            v_enrolled_count := v_enrolled_count + 1;

            IF enr.score IS NOT NULL THEN
                v_graded_count := v_graded_count + 1;
                v_score_sum := v_score_sum + enr.score;

                IF v_min_score IS NULL
                   OR enr.score < v_min_score THEN
                    v_min_score := enr.score;
                END IF;

                IF v_max_score IS NULL
                   OR enr.score > v_max_score THEN
                    v_max_score := enr.score;
                END IF;
            END IF;
        END LOOP;

        
        IF v_graded_count > 0 THEN
            v_avg_score := v_score_sum / v_graded_count;
        END IF;

        
        v_performance :=
            CASE
                WHEN v_graded_count = 0 THEN 'No results yet'
                WHEN v_avg_score >= 85 THEN 'Strong'
                WHEN v_avg_score >= 75 THEN 'Satisfactory'
                ELSE 'Needs Attention'
            END;

        DBMS_OUTPUT.PUT_LINE(CHR(10) || 'Course: ' ||
            v_course.course_code || ' - ' || v_course.course_name);

        DBMS_OUTPUT.PUT_LINE(
            'Instructor: ' || v_course.instructor
        );

        DBMS_OUTPUT.PUT_LINE(
            'Enrollment: ' || v_enrolled_count ||
            ' / ' || v_course.max_students
        );

        DBMS_OUTPUT.PUT_LINE(
            'Number graded: ' || v_graded_count
        );

        DBMS_OUTPUT.PUT_LINE(
            'Minimum score: ' ||
            NVL(TO_CHAR(ROUND(v_min_score, 1)), 'N/A')
        );

        DBMS_OUTPUT.PUT_LINE(
            'Maximum score: ' ||
            NVL(TO_CHAR(ROUND(v_max_score, 1)), 'N/A')
        );

        DBMS_OUTPUT.PUT_LINE(
            'Average score: ' ||
            NVL(TO_CHAR(ROUND(v_avg_score, 2)), 'N/A')
        );

        DBMS_OUTPUT.PUT_LINE(
            'Performance: ' || v_performance
        );

        
        IF v_avg_score IS NOT NULL
           AND v_avg_score > v_highest_avg THEN
            v_highest_avg := v_avg_score;
            v_highest_course :=
                v_course.course_code || ' - ' || v_course.course_name;
        END IF;

        
        IF v_avg_score IS NOT NULL THEN
            FOR enr IN enrollment_cursor(v_course.course_id) LOOP
                IF enr.score IS NOT NULL
                   AND enr.score < v_avg_score THEN

                    DBMS_OUTPUT.PUT_LINE(
                        'Below average: ' ||
                        enr.first_name || ' ' || enr.last_name ||
                        ' (Score: ' ||
                        TO_CHAR(ROUND(enr.score, 1)) || ')'
                    );

                    v_below_avg_total := v_below_avg_total + 1;
                END IF;
            END LOOP;
        END IF;

        IF v_enrolled_count = 0 THEN
            DBMS_OUTPUT.PUT_LINE('No students enrolled.');
        END IF;
    END LOOP;

    
    CLOSE cs_courses;

    
    DBMS_OUTPUT.PUT_LINE(CHR(10) || '========== FINAL SUMMARY ==========');

    DBMS_OUTPUT.PUT_LINE(
        'Courses processed: ' || v_courses_processed
    );

    DBMS_OUTPUT.PUT_LINE(
        'Course with highest average: ' || v_highest_course
    );

    IF v_highest_avg >= 0 THEN
        DBMS_OUTPUT.PUT_LINE(
            'Highest average score: ' ||
            TO_CHAR(ROUND(v_highest_avg, 2))
        );
    END IF;

    DBMS_OUTPUT.PUT_LINE(
        'Total below-average students found: ' ||
        v_below_avg_total
    );

END;
/














