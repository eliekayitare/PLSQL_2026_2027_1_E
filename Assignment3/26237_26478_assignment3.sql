-- Assignment 3: Cursors and Advanced Data Processing
-- Group Member: ONDO ABESSOLO Diamant Anthony (ID: 26237)
-- Group Member: Abumukiza Leon Christian (ID: 26478)

SET SERVEROUTPUT ON;
-- ===========================================
-- TASK A1: Plain SQL Graded Student Rankings
-- Student: ONDO ABESSOLO Diamant Anthony and Abumukiza Leon Christian | ID: 26237 & 26478
-- ===========================================

select 
   s.first_name || ' ' || s.last_name as student_name,
   count(e.course_id) as graded_courses_count,
   round(avg(e.score), 1) as average_score,
   max(e.score) as highest_score,
   rank() over (order by avg(e.score) desc) as score_rank
from students s
join enrollments e on s.student_id = e.student_id
where e.score is not null
group by s.student_id, s.first_name, s.last_name
having avg(e.score) >= 85
order by score_rank;


-- ===========================================
-- TASK A2: PL/SQL Fundamentals Course Fill Rates (No Cursors)
-- Student: ONDO ABESSOLO Diamant Anthony and Abumukiza Leon Christian | ID: 26237 & 26478
-- ===========================================

declare
   v_code courses.course_code%type;
   v_credits courses.credits%type;
   v_max courses.max_students%type;
   v_enrolled number;
   v_fill_rate number;
   v_label varchar2(30);
   
   v_low_count number := 0;
   v_mod_count number := 0;
   v_high_count number := 0;
begin
   dbms_output.put_line(rpad('Course Code', 15) || rpad('Credits', 10) || rpad('Enrolled', 12) || rpad('Fill Rate', 12) || 'Demand Label');
   dbms_output.put_line(rpad('-', 65, '-'));

   for v_course_id in 101 .. 115 loop
      begin
         -- Fetch course details using SELECT INTO and %TYPE variables
         select course_code, credits, max_students
         into v_code, v_credits, v_max
         from courses
         where course_id = v_course_id;

         
         select count(*)
         into v_enrolled
         from enrollments
         where course_id = v_course_id;

         
         if v_max > 0 then
            v_fill_rate := round((v_enrolled / v_max) * 100, 1);
         else
            v_fill_rate := 0;
         end if;

         
         v_label := case 
            when v_fill_rate < 20 then 'Low Demand'
            when v_fill_rate >= 20 and v_fill_rate < 50 then 'Moderate Demand'
            else 'High Demand'
         end;

         
         if v_label = 'Low Demand' then
            v_low_count := v_low_count + 1;
         elsif v_label = 'Moderate Demand' then
            v_mod_count := v_mod_count + 1;
         else
            v_high_count := v_high_count + 1;
         end if;

         
         dbms_output.put_line(
            rpad(v_code, 15) || 
            rpad(to_char(v_credits), 10) || 
            rpad(to_char(v_enrolled), 12) || 
            rpad(to_char(v_fill_rate) || '%', 12) || 
            v_label
         );

      exception
         when no_data_found then
            
            null;
      end;
   end loop;

   dbms_output.put_line(rpad('-', 65, '-'));
   dbms_output.put_line('Summary Counts:');
   dbms_output.put_line('- Low Demand (< 20%): ' || v_low_count);
   dbms_output.put_line('- Moderate Demand (20% to < 50%): ' || v_mod_count);
   dbms_output.put_line('- High Demand (>= 50%): ' || v_high_count);
end;
/



-- ===========================================
-- TASK B1: Implicit Cursor with UPDATE, SQL%FOUND, and SQL%ROWCOUNT
-- Student: ONDO ABESSOLO Diamant Anthony and Abumukiza Leon Christian | ID: 26237 & 26478
-- ===========================================


declare
begin

   update enrollments
   set status = 'Completed'
   where score is not null
     and course_id in (
        select course_id 
        from courses 
        where department = 'Mathematics'
     );

   if sql%found then
      dbms_output.put_line(sql%rowcount || ' enrollment(s) marked as Completed');
   else
      dbms_output.put_line('No enrollments updated');
   end if;

   rollback;
   dbms_output.put_line('Changes rolled back');
end;
/


-- ===========================================
-- TASK B2: Implicit Cursor with DELETE and SQL%NOTFOUND
-- Student: ONDO ABESSOLO Diamant Anthony and Abumukiza Leon Christian | ID: 26237 & 26478
-- ===========================================

declare
   v_student_id number := 1050; -- Change to test: 1050 for run 1, then 1050 for run 2
   v_course_id  number := 999;  -- Change to test: 999 first (non-existent), then 105 (existent)
begin

   delete from enrollments
   where student_id = v_student_id
     and course_id = v_course_id;

   if sql%notfound then
      dbms_output.put_line('No enrollment found for student ' || v_student_id || ' in course ' || v_course_id);
   else
      dbms_output.put_line('Enrollment removed');
   end if;

   rollback;
   dbms_output.put_line('Changes rolled back');
end;
/

/* 
   Explanation for SQL%ISOPEN:
   =================================================
   SQL%ISOPEN always returns FALSE for implicit cursors because Oracle automatically 
   manages the entire steps (Open, Fetch, and Close) behind the scenes in a single 
   server execution step. By the time control returns to the PL/SQL block after a DML 
   statement (like UPDATE or DELETE), the implicit cursor has already been automatically 
   closed by the database engine, meaning it is never left open
*/






-- ===========================================
-- TASK C1: Explicit Cursor with OPEN-FETCH-CLOSE and %ROWTYPE
-- Student: ONDO ABESSOLO Diamant Anthony and Abumukiza Leon Christian | ID: 26237 & 26478
-- ===========================================


declare
   cursor c_cohort_students is
      select student_id, first_name, last_name, email, gpa
      from students
      where enrollment_date = date '2024-09-01'
      order by gpa desc;
      
   v_student c_cohort_students%rowtype;
   v_count number := 0;
   v_total_gpa number := 0;
   v_avg_gpa number := 0;
begin

   open c_cohort_students;
   
   loop
      fetch c_cohort_students into v_student;
      exit when c_cohort_students%notfound;
      
      v_count := v_count + 1;
      v_total_gpa := v_total_gpa + coalesce(v_student.gpa, 0);
      
      dbms_output.put_line(
         v_count || '. ' || 
         v_student.first_name || ' ' || v_student.last_name || 
         ' (' || v_student.student_id || ') | ' || 
         v_student.email || ' | GPA ' || 
         to_char(v_student.gpa, '99.9')
      );
   end loop;
   
   --close explicit cursor
   close c_cohort_students;
   
   --calculate average GPA inside the code (not using SQL AVG function)
   if v_count > 0 then
      v_avg_gpa := round(v_total_gpa / v_count, 2);
   else
      v_avg_gpa := 0;
   end if;
   
   dbms_output.put_line(rpad('-', 50, '-'));
   dbms_output.put_line('Total Students in Cohort: ' || v_count);
   dbms_output.put_line('Cohort Average GPA: ' || v_avg_gpa);

exception
   when others then
      --safety rule: Close cursor in exception block if it remains open
      if c_cohort_students%isopen then
         close c_cohort_students;
      end if;
      raise;
end;
/


-- ===========================================
-- TASK C2: Cursor Attributes (%ISOPEN and %ROWCOUNT)
-- Student: ONDO ABESSOLO Diamant Anthony and Abumukiza Leon Christian | ID: 26237 & 26478
-- ===========================================

DECLARE
    CURSOR c_top_earners IS 
        SELECT first_name || ' ' || last_name AS full_name, salary 
        FROM employees 
        ORDER BY salary DESC;
        
    v_rec c_top_earners%ROWTYPE;
    v_state VARCHAR2(10);
BEGIN
    -- Check state before opening
    IF c_top_earners%ISOPEN THEN v_state := 'TRUE'; ELSE v_state := 'FALSE'; END IF;
    DBMS_OUTPUT.PUT_LINE('Cursor open before OPEN: ' || v_state);
    
    OPEN c_top_earners;
    
    -- Check state after opening
    IF c_top_earners%ISOPEN THEN v_state := 'TRUE'; ELSE v_state := 'FALSE'; END IF;
    DBMS_OUTPUT.PUT_LINE('Cursor open after OPEN: ' || v_state);
    
    LOOP
        FETCH c_top_earners INTO v_rec;
        EXIT WHEN c_top_earners%NOTFOUND OR c_top_earners%ROWCOUNT > 5;
        
        DBMS_OUTPUT.PUT_LINE(c_top_earners%ROWCOUNT || '. ' || v_rec.full_name || ' - RWF ' || v_rec.salary);
    END LOOP;
    
    DBMS_OUTPUT.PUT_LINE('ROWCOUNT after loop: ' || c_top_earners%ROWCOUNT);
    CLOSE c_top_earners;
    
    -- Check state after closing
    IF c_top_earners%ISOPEN THEN v_state := 'TRUE'; ELSE v_state := 'FALSE'; END IF;
    DBMS_OUTPUT.PUT_LINE('Cursor open after CLOSE: ' || v_state);
    
    -- Note: %ROWCOUNT is 5 here because it tracks rows fetched in this session, 
    -- not the total rows in the table.
END;
/

---
--===========================================
-- TASK D1: Cursor FOR Loop with Parameters
-- Student: ONDO ABESSOLO Diamant Anthony and Abumukiza Leon Christian | ID: 26237 & 26478
--===========================================
DECLARE
    -- Parameterized cursor for the roster
    CURSOR c_roster(p_course_id NUMBER) IS
        SELECT s.first_name || ' ' || s.last_name AS full_name, e.score, e.grade
        FROM enrollments e
        JOIN students s ON e.student_id = s.student_id
        WHERE e.course_id = p_course_id
        ORDER BY e.score DESC NULLS LAST;
        
    v_cname       courses.course_name%TYPE;
    v_count       NUMBER;
    v_graded      NUMBER;
    v_total_score NUMBER;
    v_avg_score   NUMBER;
BEGIN
    -- Use an inline cursor FOR loop to iterate over the specific course IDs
    FOR r_course IN (SELECT course_id, course_name FROM courses WHERE course_id IN (101, 103, 110) ORDER BY course_id) LOOP
        v_cname := r_course.course_name;
        DBMS_OUTPUT.PUT_LINE('=== Roster for: ' || v_cname || ' (ID: ' || r_course.course_id || ') ===');
        
        v_count := 0; 
        v_graded := 0; 
        v_total_score := 0;
        
        -- Cursor FOR loop using the parameterized cursor
        FOR r_student IN c_roster(r_course.course_id) LOOP
            v_count := v_count + 1;
            IF r_student.score IS NOT NULL THEN
                v_graded := v_graded + 1;
                v_total_score := v_total_score + r_student.score;
                DBMS_OUTPUT.PUT_LINE(r_student.full_name || ' | Score: ' || r_student.score || ' | Grade: ' || r_student.grade);
            ELSE
                DBMS_OUTPUT.PUT_LINE(r_student.full_name || ' | Not graded');
            END IF;
        END LOOP;
        
        IF v_count = 0 THEN
            DBMS_OUTPUT.PUT_LINE('No students enrolled');
        ELSE
            IF v_graded > 0 THEN
                v_avg_score := v_total_score / v_graded;
            ELSE
                v_avg_score := 0;
            END IF;
            DBMS_OUTPUT.PUT_LINE('Total: ' || v_count || ' | Graded: ' || v_graded || ' | Avg Score: ' || ROUND(v_avg_score, 1));
        END IF;
        DBMS_OUTPUT.PUT_LINE(' '); -- Blank line for readability
    END LOOP;
END;
/

--===========================================
-- TASK D2: Staff Above Department Average
-- Student: ONDO ABESSOLO Diamant Anthony and Abumukiza Leon Christian | ID: 26237 & 26478
--===========================================
DECLARE
    CURSOR c_staff(p_dept VARCHAR2, p_min NUMBER) IS
        SELECT first_name || ' ' || last_name AS full_name, salary
        FROM employees
        WHERE department = p_dept AND salary > p_min;
        
    v_avg_salary NUMBER;
    v_total_listed NUMBER := 0;
BEGIN
    FOR r_dept IN (SELECT department_name FROM departments) LOOP
        SELECT AVG(salary) INTO v_avg_salary FROM employees WHERE department = r_dept.department_name;
        
        DBMS_OUTPUT.PUT_LINE('--- ' || r_dept.department_name || ' (Avg: ' || ROUND(v_avg_salary, 2) || ') ---');
        
        IF v_avg_salary IS NULL THEN
            DBMS_OUTPUT.PUT_LINE('No staff in this department');
        ELSE
            FOR r_emp IN c_staff(r_dept.department_name, v_avg_salary) LOOP
                DBMS_OUTPUT.PUT_LINE(r_emp.full_name || ' | RWF ' || r_emp.salary || ' | Above avg by: ' || ROUND(r_emp.salary - v_avg_salary, 2));
                v_total_listed := v_total_listed + 1;
            END LOOP;
        END IF;
    END LOOP;
    DBMS_OUTPUT.PUT_LINE('Total employees listed: ' || v_total_listed);
END;
/

--===========================================
-- TASK E1: Cursor Variables (SYS_REFCURSOR)
-- Student: ONDO ABESSOLO Diamant Anthony and Abumukiza Leon Christian | ID: 26237 & 26478
--===========================================
DECLARE
    v_cur      SYS_REFCURSOR;
    v_report   VARCHAR2(20);
    v_sid      students.student_id%TYPE;
    v_name     VARCHAR2(100);
    v_gpa      students.gpa%TYPE;
    v_date     students.enrollment_date%TYPE;
    v_count    NUMBER := 0;
    
    TYPE report_arr IS TABLE OF VARCHAR2(20);
    v_reports report_arr := report_arr('HONOURS', 'PROBATION', 'NEW_INTAKE', 'UNKNOWN');
BEGIN
    FOR i IN 1..v_reports.COUNT LOOP
        v_report := v_reports(i);
        v_count := 0;
        DBMS_OUTPUT.PUT_LINE('=== REPORT: ' || v_report || ' ===');
        
        IF v_report = 'HONOURS' THEN
            OPEN v_cur FOR SELECT student_id, first_name||' '||last_name, gpa, enrollment_date FROM students WHERE gpa >= 3.7 ORDER BY gpa DESC;
        ELSIF v_report = 'PROBATION' THEN
            OPEN v_cur FOR SELECT student_id, first_name||' '||last_name, gpa, enrollment_date FROM students WHERE gpa < 3.0 ORDER BY gpa ASC;
        ELSIF v_report = 'NEW_INTAKE' THEN
            OPEN v_cur FOR SELECT student_id, first_name||' '||last_name, gpa, enrollment_date FROM students WHERE enrollment_date >= DATE '2024-09-01' ORDER BY enrollment_date DESC;
        ELSE
            DBMS_OUTPUT.PUT_LINE('Unknown report type');
            CONTINUE;
        END IF;
        
        LOOP
            FETCH v_cur INTO v_sid, v_name, v_gpa, v_date;
            EXIT WHEN v_cur%NOTFOUND;
            DBMS_OUTPUT.PUT_LINE(v_sid || ' | ' || v_name || ' | GPA: ' || v_gpa);
            v_count := v_count + 1;
        END LOOP;
        
        DBMS_OUTPUT.PUT_LINE('Row count: ' || v_cur%ROWCOUNT);
        CLOSE v_cur;
    END LOOP;
END;
/

--===========================================
-- TASK F1: FOR UPDATE and WHERE CURRENT OF
-- Student: ONDO ABESSOLO Diamant Anthony and Abumukiza Leon Christian | ID: 26237 & 26478
--===========================================
DECLARE
    CURSOR c_curve IS
        SELECT enrollment_id, student_id, score, grade
        FROM enrollments
        WHERE course_id = 101 AND score IS NOT NULL AND score < 80
        FOR UPDATE OF score, grade;
        
    v_new_score NUMBER;
    v_new_grade VARCHAR2(2);
    v_count     NUMBER := 0;
BEGIN
    FOR r IN c_curve LOOP
        v_new_score := LEAST(r.score + 3, 100);
        v_new_grade := CASE
            WHEN v_new_score >= 90 THEN 'A'
            WHEN v_new_score >= 80 THEN 'B'
            WHEN v_new_score >= 70 THEN 'C'
            WHEN v_new_score >= 60 THEN 'D'
            ELSE 'F'
        END;
        
        UPDATE enrollments 
        SET score = v_new_score, grade = v_new_grade 
        WHERE CURRENT OF c_curve;
        
        DBMS_OUTPUT.PUT_LINE('Student ' || r.student_id || ': ' || r.score || '(' || r.grade || ') -> ' || v_new_score || '(' || v_new_grade || ')');
        v_count := v_count + 1;
    END LOOP;
    
    DBMS_OUTPUT.PUT_LINE('Total curved: ' || v_count);
    ROLLBACK;
    -- Note: FOR UPDATE locks the rows to prevent other sessions from modifying them 
    -- while we process the curve. Locks are released immediately upon ROLLBACK or COMMIT.
END;
/

--===========================================
-- TASK G1: Combined Challenge (CS Performance Report)
-- Student: ONDO ABESSOLO Diamant Anthony and Abumukiza Leon Christian | ID: 26237 & 26478
--===========================================
DECLARE
    -- Outer explicit cursor for CS courses
    CURSOR c_cs_courses IS
        SELECT course_id, course_code, course_name, instructor, max_students
        FROM courses
        WHERE department = 'Computer Science'
        ORDER BY course_code;
        
    -- Inner parameterized cursor for enrollments
    CURSOR c_enrollments(p_cid NUMBER) IS
        SELECT s.first_name || ' ' || s.last_name AS full_name, score
        FROM enrollments e 
        JOIN students s ON e.student_id = s.student_id
        WHERE e.course_id = p_cid;
        
    v_rec          c_cs_courses%ROWTYPE;
    v_count        NUMBER := 0;
    v_graded       NUMBER;
    v_min          NUMBER;
    v_max          NUMBER;
    v_avg          NUMBER;
    v_label        VARCHAR2(30);
    v_below_avg    NUMBER;
    v_total_below  NUMBER := 0;
    v_highest_avg  NUMBER := 0;
    v_best_course  VARCHAR2(100);
    v_total_score  NUMBER; -- PROPERLY DECLARED HERE
BEGIN
    OPEN c_cs_courses;
    LOOP
        FETCH c_cs_courses INTO v_rec;
        EXIT WHEN c_cs_courses%NOTFOUND;
        v_count := v_count + 1;
        
        -- Reset counters for each course iteration
        v_graded := 0; 
        v_min := 9999; 
        v_max := 0; 
        v_avg := 0; 
        v_below_avg := 0;
        v_total_score := 0;
        
        -- Inner cursor FOR loop to process enrollments and calculate stats
        FOR r_enr IN c_enrollments(v_rec.course_id) LOOP
            IF r_enr.score IS NOT NULL THEN
                v_graded := v_graded + 1;
                v_total_score := v_total_score + r_enr.score;
                IF r_enr.score < v_min THEN v_min := r_enr.score; END IF;
                IF r_enr.score > v_max THEN v_max := r_enr.score; END IF;
            END IF;
        END LOOP;
        
        -- Calculate average and assign label
        IF v_graded > 0 THEN
            v_avg := v_total_score / v_graded;
            v_label := CASE
                WHEN v_avg >= 85 THEN 'Strong'
                WHEN v_avg >= 75 THEN 'Satisfactory'
                ELSE 'Needs Attention'
            END;
        ELSE
            v_label := 'No results yet';
            v_min := 0; 
            v_max := 0;
        END IF;
        
        -- Track the course with the highest average
        IF v_avg > v_highest_avg THEN
            v_highest_avg := v_avg;
            v_best_course := v_rec.course_name;
        END IF;
        
        -- Print course summary
        DBMS_OUTPUT.PUT_LINE('=== ' || v_rec.course_code || ': ' || v_rec.course_name || ' ===');
        DBMS_OUTPUT.PUT_LINE('Instructor: ' || v_rec.instructor || ' | Enrolled: ' || v_graded || '/' || v_rec.max_students);
        DBMS_OUTPUT.PUT_LINE('Min: ' || v_min || ' | Max: ' || v_max || ' | Avg: ' || ROUND(v_avg, 1) || ' | Label: ' || v_label);
        
        -- Print below average students
        DBMS_OUTPUT.PUT_LINE('Below Average Students:');
        FOR r_enr IN c_enrollments(v_rec.course_id) LOOP
            IF r_enr.score IS NOT NULL AND r_enr.score < v_avg THEN
                DBMS_OUTPUT.PUT_LINE('- ' || r_enr.full_name || ' (' || r_enr.score || ')');
                v_below_avg := v_below_avg + 1;
            END IF;
        END LOOP;
        
        IF v_below_avg = 0 THEN
            DBMS_OUTPUT.PUT_LINE('- None');
        END IF;
        
        v_total_below := v_total_below + v_below_avg;
        DBMS_OUTPUT.PUT_LINE(' '); -- Blank line for readability
    END LOOP;
    CLOSE c_cs_courses;
    
    -- Final Summary
    DBMS_OUTPUT.PUT_LINE('=========================================')
    DBMS_OUTPUT.PUT_LINE('Summary:');
    DBMS_OUTPUT.PUT_LINE('Courses processed: ' || v_count);
    IF v_count > 0 THEN
        DBMS_OUTPUT.PUT_LINE('Highest Avg Course: ' || v_best_course || ' (' || ROUND(v_highest_avg, 1) || ')');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Highest Avg Course: None');
    END IF;
    DBMS_OUTPUT.PUT_LINE('Total below-avg students: ' || v_total_below);
END;
/
