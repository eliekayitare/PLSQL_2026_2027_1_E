SET SERVEROUTPUT ON;
-- ===========================================
-- TASK A1: SQL - Top students by average score with RANK()
-- Student: Abijuru Annabelle Marie Pierre , Keza Uluat Kendra | ID: 28929,29083
-- ===========================================
-- Join students to their graded enrollments, aggregate per student,
-- keep averages >= 85 with HAVING, and rank by average (highest = 1).
SELECT s.first_name || ' ' || s.last_name           AS full_name,
       COUNT(e.score)                                AS graded_courses,
       ROUND(AVG(e.score), 1)                        AS avg_score,
       MAX(e.score)                                  AS highest_score,
       RANK() OVER (ORDER BY AVG(e.score) DESC)      AS score_rank
FROM   students s
JOIN   enrollments e ON e.student_id = s.student_id
WHERE  e.score IS NOT NULL
GROUP  BY s.student_id, s.first_name, s.last_name
HAVING AVG(e.score) >= 85
ORDER  BY score_rank;




 
-- ===========================================
-- TASK A2: Numeric FOR loop + SELECT INTO + CASE + IF counters
-- Student:  Abijuru Annabelle Marie Pierre , Keza Uluat Kendra | ID: 28929,29083
-- ===========================================
DECLARE
    v_code      courses.course_code%TYPE;
    v_credits   courses.credits%TYPE;
    v_max       courses.max_students%TYPE;
    v_enrolled  NUMBER;          -- number of enrollments for the course
    v_fill      NUMBER;          -- fill rate in %
    v_label     VARCHAR2(20);
    v_low       NUMBER := 0;     -- counters per label
    v_moderate  NUMBER := 0;
    v_high      NUMBER := 0;
BEGIN
    -- One iteration (and two queries) per course_id 101..115
    FOR i IN 101 .. 115 LOOP
        BEGIN
            SELECT course_code, credits, max_students
            INTO   v_code, v_credits, v_max
            FROM   courses
            WHERE  course_id = i;
 
            SELECT COUNT(*) INTO v_enrolled
            FROM   enrollments
            WHERE  course_id = i;
 
            -- NULLIF avoids division by zero if max_students is 0
            v_fill := ROUND(v_enrolled / NULLIF(v_max, 0) * 100, 1);
 
            -- Label the course by fill rate
            v_label := CASE
                         WHEN v_fill < 20 THEN 'Low Demand'
                         WHEN v_fill < 50 THEN 'Moderate Demand'
                         ELSE 'High Demand'
                       END;
 
            -- Count each label with IF
            IF v_label = 'Low Demand' THEN
                v_low := v_low + 1;
            ELSIF v_label = 'Moderate Demand' THEN
                v_moderate := v_moderate + 1;
            ELSE
                v_high := v_high + 1;
            END IF;
 
            DBMS_OUTPUT.PUT_LINE(v_code || ' | Credits: ' || v_credits ||
                                 ' | Enrolled: ' || v_enrolled ||
                                 ' | Fill: ' || v_fill || '% | ' || v_label);
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                DBMS_OUTPUT.PUT_LINE('Course ' || i || ' not found');
        END;
    END LOOP;
 
    DBMS_OUTPUT.PUT_LINE('-----------------------------');
    DBMS_OUTPUT.PUT_LINE('Low Demand: '      || v_low);
    DBMS_OUTPUT.PUT_LINE('Moderate Demand: ' || v_moderate);
    DBMS_OUTPUT.PUT_LINE('High Demand: '     || v_high);
END;
/



 
-- ===========================================
-- TASK B1: Implicit cursor - SQL%FOUND and SQL%ROWCOUNT
-- Student: Abijuru Annabelle Marie Pierre , Keza Uluat Kendra | ID: 28929,29083
-- ===========================================
BEGIN
    -- Single UPDATE; course IDs come from a subquery, not typed by hand
    UPDATE enrollments
    SET    status = 'Completed'
    WHERE  score IS NOT NULL
    AND    course_id IN (SELECT course_id
                         FROM   courses
                         WHERE  department = 'Mathematics');
 
    -- Read the implicit cursor attributes immediately after the DML
    IF SQL%FOUND THEN
        DBMS_OUTPUT.PUT_LINE(SQL%ROWCOUNT || ' enrollment(s) marked as Completed');
    ELSE
        DBMS_OUTPUT.PUT_LINE('No enrollments updated');
    END IF;
 
    -- COMMIT would have saved the status changes permanently.
    ROLLBACK;
    DBMS_OUTPUT.PUT_LINE('Changes rolled back');
END;
/



 
-- ===========================================
-- TASK B2: Implicit cursor - SQL%NOTFOUND (Run 1: student 1050, course 999)
-- Student: Abijuru Annabelle Marie Pierre , Keza Uluat Kendra | ID: 28929,29083
-- ===========================================
-- SQL%ISOPEN is always FALSE for implicit cursors because Oracle opens the
-- implicit cursor for the DML and closes it automatically as soon as the
-- statement finishes, before our code can check it.
DECLARE
    v_student_id enrollments.student_id%TYPE := 1050;
    v_course_id  enrollments.course_id%TYPE  := 999;
BEGIN
    DELETE FROM enrollments
    WHERE  student_id = v_student_id
    AND    course_id  = v_course_id;
 
    IF SQL%NOTFOUND THEN
        DBMS_OUTPUT.PUT_LINE('No enrollment found for student ' || v_student_id ||
                             ' in course ' || v_course_id);
    ELSE
        DBMS_OUTPUT.PUT_LINE('Enrollment removed');
    END IF;
 
    -- COMMIT would have made the delete permanent.
    ROLLBACK;
END;
/
 
-- ===========================================
-- TASK B2: Implicit cursor - SQL%NOTFOUND (Run 2: student 1050, course 105)
-- Student: Abijuru Annabelle Marie Pierre , Keza Uluat Kendra | ID: 28929,29083
-- ===========================================
DECLARE
    v_student_id enrollments.student_id%TYPE := 1050;
    v_course_id  enrollments.course_id%TYPE  := 105;
BEGIN
    DELETE FROM enrollments
    WHERE  student_id = v_student_id
    AND    course_id  = v_course_id;
 
    IF SQL%NOTFOUND THEN
        DBMS_OUTPUT.PUT_LINE('No enrollment found for student ' || v_student_id ||
                             ' in course ' || v_course_id);
    ELSE
        DBMS_OUTPUT.PUT_LINE('Enrollment removed');
    END IF;
 
    -- COMMIT would have made the delete permanent.
    ROLLBACK;
END;
/

 
-- ===========================================
-- TASK C1: Explicit Cursor with OPEN-FETCH-CLOSE
-- Student: Abijuru Annabelle Marie Pierre , Keza Uluat Kendra | ID: 28929,29083
-- ===========================================
DECLARE
    -- All students of the 2024-09-01 cohort, best GPA first
    CURSOR c_cohort IS
        SELECT student_id,
               first_name || ' ' || last_name AS full_name,
               email,
               gpa
        FROM   students
        WHERE  enrollment_date = DATE '2024-09-01'
        ORDER  BY gpa DESC;
 
    r_student c_cohort%ROWTYPE;   -- one record holds a fetched row
    v_count   NUMBER := 0;
    v_total   NUMBER := 0;        -- running GPA sum (no AVG)
BEGIN
    OPEN c_cohort;
    LOOP
        FETCH c_cohort INTO r_student;
        EXIT WHEN c_cohort%NOTFOUND;
 
        v_count := v_count + 1;
        v_total := v_total + r_student.gpa;
 
        DBMS_OUTPUT.PUT_LINE(v_count || '. ' || r_student.full_name ||
                             ' (' || r_student.student_id || ') | ' ||
                             r_student.email || ' | GPA ' ||
                             TO_CHAR(r_student.gpa, 'FM0.0'));
    END LOOP;
    CLOSE c_cohort;
 
    DBMS_OUTPUT.PUT_LINE('Total students: ' || v_count);
    IF v_count > 0 THEN
        DBMS_OUTPUT.PUT_LINE('Average GPA: ' || ROUND(v_total / v_count, 2));
    END IF;
EXCEPTION
    WHEN OTHERS THEN
        IF c_cohort%ISOPEN THEN CLOSE c_cohort; END IF;   -- always close
        DBMS_OUTPUT.PUT_LINE('Error: ' || SQLERRM);
END;
/



 
-- ===========================================
-- TASK C2: Explicit cursor attributes (%ISOPEN, %ROWCOUNT)
-- Student: Abijuru Annabelle Marie Pierre , Keza Uluat Kendra | ID: 28929,29083
-- ===========================================
-- %ROWCOUNT after the loop is 5, not the number of employees, because it
-- counts only rows FETCHED so far. We stopped after 5 fetches, so the
-- remaining 35 rows were never fetched.
DECLARE
    CURSOR c_emp IS
        SELECT employee_id,
               first_name || ' ' || last_name AS full_name,
               salary
        FROM   employees
        ORDER  BY salary DESC;
 
    r_emp c_emp%ROWTYPE;
BEGIN
    DBMS_OUTPUT.PUT_LINE('Before OPEN: ' ||
        CASE WHEN c_emp%ISOPEN THEN 'OPEN' ELSE 'CLOSED' END);
 
    OPEN c_emp;
    DBMS_OUTPUT.PUT_LINE('After OPEN: ' ||
        CASE WHEN c_emp%ISOPEN THEN 'OPEN' ELSE 'CLOSED' END);
 
    LOOP
        FETCH c_emp INTO r_emp;
        EXIT WHEN c_emp%NOTFOUND;
        -- %ROWCOUNT numbers the line
        DBMS_OUTPUT.PUT_LINE(c_emp%ROWCOUNT || '. ' || r_emp.full_name ||
                             ' - ' || r_emp.salary);
        -- %ROWCOUNT also stops the loop at 5
        EXIT WHEN c_emp%ROWCOUNT >= 5;
    END LOOP;
 
    DBMS_OUTPUT.PUT_LINE('%ROWCOUNT after loop: ' || c_emp%ROWCOUNT);
    CLOSE c_emp;
    DBMS_OUTPUT.PUT_LINE('After CLOSE: ' ||
        CASE WHEN c_emp%ISOPEN THEN 'OPEN' ELSE 'CLOSED' END);
EXCEPTION
    WHEN OTHERS THEN
        IF c_emp%ISOPEN THEN CLOSE c_emp; END IF;
        DBMS_OUTPUT.PUT_LINE('Error: ' || SQLERRM);
END;
/



 
-- ===========================================
-- TASK D1: Cursor with parameter + cursor FOR loop (Course Roster)
-- Student:Abijuru Annabelle Marie Pierre , Keza Uluat Kendra | ID: 28929,29083
-- ===========================================
DECLARE
    -- Students of one course; highest score first, ungraded last
    CURSOR c_roster (p_course_id courses.course_id%TYPE) IS
        SELECT s.first_name || ' ' || s.last_name AS full_name,
               e.score,
               e.grade
        FROM   enrollments e
        JOIN   students s ON s.student_id = e.student_id
        WHERE  e.course_id = p_course_id
        ORDER  BY e.score DESC NULLS LAST;
 
    v_students NUMBER;
    v_graded   NUMBER;
    v_sum      NUMBER;
BEGIN
    -- Loop over the three requested courses
    FOR c IN (SELECT course_id, course_name
              FROM   courses
              WHERE  course_id IN (101, 103, 110)
              ORDER  BY course_id) LOOP
 
        DBMS_OUTPUT.PUT_LINE('=== ' || c.course_id || ' - ' || c.course_name || ' ===');
        v_students := 0; v_graded := 0; v_sum := 0;
 
        FOR r IN c_roster(c.course_id) LOOP
            v_students := v_students + 1;
            IF r.score IS NULL THEN
                DBMS_OUTPUT.PUT_LINE('  ' || r.full_name || ' | Not graded');
            ELSE
                v_graded := v_graded + 1;
                v_sum    := v_sum + r.score;
                DBMS_OUTPUT.PUT_LINE('  ' || r.full_name || ' | ' ||
                                     r.score || ' | ' || r.grade);
            END IF;
        END LOOP;
 
        IF v_students = 0 THEN
            DBMS_OUTPUT.PUT_LINE('  No students enrolled');
        ELSE
            DBMS_OUTPUT.PUT_LINE('  Students: ' || v_students ||
                                 ' | Graded: ' || v_graded ||
                                 ' | Average: ' ||
                                 CASE WHEN v_graded > 0
                                      THEN TO_CHAR(ROUND(v_sum / v_graded, 1))
                                      ELSE 'N/A' END);
        END IF;
        DBMS_OUTPUT.PUT_LINE('');
    END LOOP;
END;
/


-- ===========================================
-- TASK D2: Outer FOR loop + cursor with two parameters
-- Student: Abijuru Annabelle Marie Pierre , Keza Uluat Kendra | ID: 28929,29083
-- ===========================================
DECLARE
    -- Employees of one department earning more than p_min_salary
    -- EMPLOYEES.department holds the department name, so we match it
    -- against DEPARTMENTS.department_name
    CURSOR c_staff (p_department employees.department%TYPE,
                    p_min_salary employees.salary%TYPE) IS
        SELECT first_name || ' ' || last_name AS full_name,
               salary
        FROM   employees
        WHERE  department = p_department
        AND    salary > p_min_salary
        ORDER  BY salary DESC;
 
    v_avg   employees.salary%TYPE;
    v_staff NUMBER;
    v_total NUMBER := 0;          -- employees listed across all departments
BEGIN
    FOR d IN (SELECT department_id, department_name
              FROM   departments
              ORDER  BY department_id) LOOP
 
        DBMS_OUTPUT.PUT_LINE('=== ' || d.department_name || ' ===');
 
        -- Department average (one row, so SELECT INTO is safe)
        SELECT COUNT(*), AVG(salary)
        INTO   v_staff, v_avg
        FROM   employees
        WHERE  department = d.department_name;
 
        IF v_staff = 0 THEN
            DBMS_OUTPUT.PUT_LINE('  No staff in this department');
        ELSE
            DBMS_OUTPUT.PUT_LINE('  Average salary: ' || ROUND(v_avg, 2));
            FOR e IN c_staff(d.department_name, v_avg) LOOP
                v_total := v_total + 1;
                DBMS_OUTPUT.PUT_LINE('  ' || e.full_name || ' | ' || e.salary ||
                                     ' | +' || ROUND(e.salary - v_avg, 2) ||
                                     ' above average');
            END LOOP;
        END IF;
    END LOOP;
 
    DBMS_OUTPUT.PUT_LINE('Total employees listed: ' || v_total);
END;
/
 
  
 
-- ===========================================
-- TASK E1: SYS_REFCURSOR - one cursor, three reports
-- Student: Abijuru Annabelle Marie Pierre , Keza Uluat Kendra | ID: 28929,29083
-- Run 4 times: 'HONOURS', 'PROBATION', 'NEW_INTAKE', and 'OTHER'
-- ===========================================
DECLARE
    c_report  SYS_REFCURSOR;
    v_report  VARCHAR2(20) := 'OTHER';   -- change value for each run
    v_id      students.student_id%TYPE;
    v_name    VARCHAR2(200);
    v_gpa     students.gpa%TYPE;
    v_date    students.enrollment_date%TYPE;
BEGIN
    -- Same columns in every query so one FETCH loop works for all
    IF v_report = 'HONOURS' THEN
        OPEN c_report FOR
            SELECT student_id, first_name || ' ' || last_name, gpa, enrollment_date
            FROM   students WHERE gpa >= 3.7 ORDER BY gpa DESC;
    ELSIF v_report = 'PROBATION' THEN
        OPEN c_report FOR
            SELECT student_id, first_name || ' ' || last_name, gpa, enrollment_date
            FROM   students WHERE gpa < 3.0 ORDER BY gpa ASC;
    ELSIF v_report = 'NEW_INTAKE' THEN
        OPEN c_report FOR
            SELECT student_id, first_name || ' ' || last_name, gpa, enrollment_date
            FROM   students WHERE enrollment_date >= DATE '2024-09-01'
            ORDER  BY enrollment_date DESC;
    ELSE
        DBMS_OUTPUT.PUT_LINE('Unknown report type');
    END IF;
 
    -- Only fetch if a cursor was opened
    IF c_report%ISOPEN THEN
        DBMS_OUTPUT.PUT_LINE('Report: ' || v_report);
        LOOP
            FETCH c_report INTO v_id, v_name, v_gpa, v_date;
            EXIT WHEN c_report%NOTFOUND;
            DBMS_OUTPUT.PUT_LINE(v_id || ' | ' || v_name || ' | GPA ' || v_gpa ||
                                 ' | ' || TO_CHAR(v_date, 'YYYY-MM-DD'));
        END LOOP;
        DBMS_OUTPUT.PUT_LINE('Rows: ' || c_report%ROWCOUNT);
        CLOSE c_report;
    END IF;
EXCEPTION
    WHEN OTHERS THEN
        IF c_report%ISOPEN THEN CLOSE c_report; END IF;
        DBMS_OUTPUT.PUT_LINE('Error: ' || SQLERRM);
END;
/


-- ===========================================
-- TASK F1: FOR UPDATE + WHERE CURRENT OF (Score curve, course 101)
-- Student:  Abijuru Annabelle Marie Pierre , Keza Uluat Kendra | ID: 28929,29083
-- ===========================================
-- FOR UPDATE locks the selected rows when the cursor opens, so no other
-- session can change those scores/grades while we are curving them (no lost
-- updates). The locks are released at COMMIT or ROLLBACK, not at CLOSE.
DECLARE
    CURSOR c_curve IS
        SELECT student_id, score, grade
        FROM   enrollments
        WHERE  course_id = 101
        AND    score IS NOT NULL
        AND    score < 80
        FOR UPDATE OF score, grade;
 
    v_new_score enrollments.score%TYPE;
    v_new_grade enrollments.grade%TYPE;
    v_count     NUMBER := 0;
BEGIN
    FOR r IN c_curve LOOP
        v_new_score := LEAST(r.score + 3, 100);   -- never above 100
 
        -- Assignment 2 grading scale
        v_new_grade := CASE
                         WHEN v_new_score >= 90 THEN 'A'
                         WHEN v_new_score >= 80 THEN 'B'
                         WHEN v_new_score >= 70 THEN 'C'
                         WHEN v_new_score >= 60 THEN 'D'
                         ELSE 'F'
                       END;
 
        -- Update exactly the row the cursor is on
        UPDATE enrollments
        SET    score = v_new_score,
               grade = v_new_grade
        WHERE  CURRENT OF c_curve;
 
        v_count := v_count + 1;
        DBMS_OUTPUT.PUT_LINE('Student ' || r.student_id || ': ' ||
                             TO_CHAR(r.score, 'FM990.0') || ' (' || r.grade || ') -> ' ||
                             TO_CHAR(v_new_score, 'FM990.0') || ' (' || v_new_grade || ')');
    END LOOP;
 
    DBMS_OUTPUT.PUT_LINE('Enrollments curved: ' || v_count);
    -- COMMIT would have saved the curved scores and released the locks.
    ROLLBACK;
    DBMS_OUTPUT.PUT_LINE('Changes rolled back');
END;
/



 
-- ===========================================
-- TASK G1: Computer Science Course Performance Report
-- Student:  Abijuru Annabelle Marie Pierre , Keza Uluat Kendra | ID: 28929,29083
-- ===========================================
DECLARE
    -- Outer explicit cursor: CS courses in course_code order
    CURSOR c_cs IS
        SELECT course_id, course_code, course_name, instructor, max_students
        FROM   courses
        WHERE  department = 'Computer Science'
        ORDER  BY course_code;
 
    -- Inner parameterised cursor: enrollments of one course
    CURSOR c_enr (p_course_id courses.course_id%TYPE) IS
        SELECT s.first_name || ' ' || s.last_name AS full_name,
               e.score
        FROM   enrollments e
        JOIN   students s ON s.student_id = e.student_id
        WHERE  e.course_id = p_course_id;
 
    r_course c_cs%ROWTYPE;
 
    v_enrolled  NUMBER;
    v_graded    NUMBER;
    v_sum       NUMBER;
    v_min       enrollments.score%TYPE;
    v_max       enrollments.score%TYPE;
    v_avg       NUMBER;
    v_label     VARCHAR2(20);
    v_below     NUMBER;
 
    -- Summary
    v_courses      NUMBER := 0;
    v_best_avg     NUMBER;
    v_best_course  courses.course_code%TYPE;
    v_total_below  NUMBER := 0;
BEGIN
    OPEN c_cs;
    LOOP
        FETCH c_cs INTO r_course;
        EXIT WHEN c_cs%NOTFOUND;
 
        v_courses  := v_courses + 1;
        v_enrolled := 0; v_graded := 0; v_sum := 0;
        v_min := NULL; v_max := NULL; v_avg := NULL; v_below := 0;
 
        -- Pass 1: count, min, max, sum
        FOR e IN c_enr(r_course.course_id) LOOP
            v_enrolled := v_enrolled + 1;
            IF e.score IS NOT NULL THEN
                v_graded := v_graded + 1;
                v_sum    := v_sum + e.score;
                IF v_min IS NULL OR e.score < v_min THEN v_min := e.score; END IF;
                IF v_max IS NULL OR e.score > v_max THEN v_max := e.score; END IF;
            END IF;
        END LOOP;
 
        IF v_graded > 0 THEN
            v_avg := ROUND(v_sum / v_graded, 2);
        END IF;
 
        v_label := CASE
                     WHEN v_graded = 0 THEN 'No results yet'
                     WHEN v_avg >= 85  THEN 'Strong'
                     WHEN v_avg >= 75  THEN 'Satisfactory'
                     ELSE 'Needs Attention'
                   END;
 
        DBMS_OUTPUT.PUT_LINE('=== ' || r_course.course_code || ' - ' || r_course.course_name || ' ===');
        DBMS_OUTPUT.PUT_LINE('Instructor: ' || r_course.instructor);
        DBMS_OUTPUT.PUT_LINE('Enrolled: ' || v_enrolled || ' / ' || r_course.max_students);
        DBMS_OUTPUT.PUT_LINE('Graded: ' || v_graded);
        DBMS_OUTPUT.PUT_LINE('Min: ' || NVL(TO_CHAR(v_min), 'N/A') ||
                             ' | Max: ' || NVL(TO_CHAR(v_max), 'N/A') ||
                             ' | Avg: ' || NVL(TO_CHAR(v_avg), 'N/A'));
        DBMS_OUTPUT.PUT_LINE('Label: ' || v_label);
 
        -- Pass 2: students below the course average
        IF v_graded > 0 THEN
            DBMS_OUTPUT.PUT_LINE('Below average:');
            FOR e IN c_enr(r_course.course_id) LOOP
                IF e.score IS NOT NULL AND e.score < v_avg THEN
                    v_below := v_below + 1;
                    DBMS_OUTPUT.PUT_LINE('  - ' || e.full_name || ' (' || e.score || ')');
                END IF;
            END LOOP;
            IF v_below = 0 THEN
                DBMS_OUTPUT.PUT_LINE('  None');
            END IF;
 
            -- Track best average
            IF v_best_avg IS NULL OR v_avg > v_best_avg THEN
                v_best_avg    := v_avg;
                v_best_course := r_course.course_code;
            END IF;
        END IF;
 
        v_total_below := v_total_below + v_below;
        DBMS_OUTPUT.PUT_LINE('');
    END LOOP;
    CLOSE c_cs;
 
    DBMS_OUTPUT.PUT_LINE('===== SUMMARY =====');
    DBMS_OUTPUT.PUT_LINE('Courses processed: ' || v_courses);
    DBMS_OUTPUT.PUT_LINE('Highest average: ' || NVL(v_best_course, 'N/A') ||
                         ' (' || NVL(TO_CHAR(v_best_avg), 'N/A') || ')');
    DBMS_OUTPUT.PUT_LINE('Total below-average students: ' || v_total_below);
EXCEPTION
    WHEN OTHERS THEN
        IF c_cs%ISOPEN THEN CLOSE c_cs; END IF;
        DBMS_OUTPUT.PUT_LINE('Error: ' || SQLERRM);
END;
/
 
 