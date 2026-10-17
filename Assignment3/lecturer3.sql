
-----SECTION A: Recap of previous Chapters
-- NAME: -Iranzi Fidele 29604
         --Manzi Dickson 29863

-- A1 Summary: Lists students with an average score of 85 or above, showing their full name, 
-- count of graded courses, rounded average score, highest score, and RANK() ordered by rank.

SET SERVEROUTPUT on
select 
    s.first_name || ' ' || s.last_name AS full_name,
    COUNT(e.score) AS num_graded_courses,
    ROUND(AVG(e.score), 1) AS average_score,
    MAX(e.score) AS highest_score,
    RANK() OVER (ORDER BY AVG(e.score) DESC) AS rank
from
    students s
join
    enrollments e ON s.student_id = e.student_id
where  
    e.score IS NOT NULL
GROUP BY 
    s.student_id, s.first_name, s.last_name
having
    AVG(e.score) >= 85
Order by 
    rank;
     
--- A2 Summary: Loops through course IDs 101 to 115 using SELECT INTO and %TYPE variables, 
-- prints course code, credits, enrollment count, and rounded fill rate, categorizes demand 
-- using CASE, counts each category using IF statements, and prints the final summary counts.
SET SERVEROUTPUT ON;

declare
    v_course_code      courses.course_code%TYPE;
    v_credits          courses.credits%TYPE;
    v_max_students     courses.max_students%TYPE;
    v_enrolled         NUMBER;
    v_fill_rate        NUMBER;
    v_label            VARCHAR2(30);
    
    v_low_count        NUMBER := 0;
    v_moderate_count   NUMBER := 0;
    v_high_count       NUMBER := 0;
begin
    FOR i IN 101..115 LOOP
        begin
            -- Fetch course details using SELECT INTO with %TYPE variables
            select course_code, credits, max_students
            into v_course_code, v_credits, v_max_students
            from courses
            where course_id = i;
            
            -- Count enrolled students for the course
            select count(*)
            into v_enrolled
            from enrollments
            where course_id = i;
            
            -- Calculate fill rate (handle potential division by zero if max_students is 0)
            IF v_max_students > 0 THEN
                v_fill_rate := ROUND((v_enrolled / v_max_students) * 100, 1);
            ELSE
                v_fill_rate := 0;
            END IF;
            
            -- Determine label using CASE based on fill rate
            v_label := CASE 
                WHEN v_fill_rate < 20 THEN 'Low Demand'
                WHEN v_fill_rate < 50 THEN 'Moderate Demand'
                ELSE 'High Demand'
            end;
            
            -- Use IF statements to keep a count for each label
            IF v_label = 'Low Demand' THEN
                v_low_count := v_low_count + 1;
            ELSIF v_label = 'Moderate Demand' THEN
                v_moderate_count := v_moderate_count + 1;
            ELSE
                v_high_count := v_high_count + 1;
            END IF;
            
            -- Print one line per course
            DBMS_OUTPUT.PUT_LINE('Course Code: ' || v_course_code || 
                                 ' | Credits: ' || v_credits || 
                                 ' | Enrolled: ' || v_enrolled || 
                                 ' | Fill Rate: ' || v_fill_rate || '%' || 
                                 ' | Demand: ' || v_label);
                                 
        exception
            when NO_DATA_FOUND then
                -- Skip if a course_id in the range 101..115 does not exist in the table
                null;
        end;
    end loop;
    
    -- Print the three counts after the loop
    DBMS_OUTPUT.PUT_LINE('----------------------------------------');
    DBMS_OUTPUT.PUT_LINE('SUMMARY COUNTS OF COURSE DEMAND:');
    DBMS_OUTPUT.PUT_LINE('Low Demand (< 20%): ' || v_low_count);
    DBMS_OUTPUT.PUT_LINE('Moderate Demand (20% to < 50%): ' || v_moderate_count);
    DBMS_OUTPUT.PUT_LINE('High Demand (>= 50%): ' || v_high_count);
end;
/     
     --SECTION B: Implicit Cursors

-- NAME: -Iranzi Fidele 29604
         --Manzi Dickson 29863

     
 -- B1 Summary: Updates the status of graded enrollments in Mathematics department courses to 'Completed' 
-- using a subquery, checks and prints the affected row count using SQL%FOUND and SQL%ROWCOUNT, rolls back changes, and prints a confirmation message.

SET SERVEROUTPUT ON;

begin
    -- Perform the single UPDATE statement using a subquery for the Mathematics department
    update enrollments
    set status = 'Completed'
    where score IS NOT NULL
      AND course_id IN (
          select course_id 
          from courses 
          where department = 'Mathematics'
      );
    
    -- Check results using SQL%FOUND and SQL%ROWCOUNT
    IF SQL%FOUND THEN
        DBMS_OUTPUT.PUT_LINE(SQL%ROWCOUNT || ' enrollment(s) marked as Completed');
    ELSE
        DBMS_OUTPUT.PUT_LINE('No enrollments updated');
    end if;
    
    -- Rollback changes as requested
    rollback;
    DBMS_OUTPUT.PUT_LINE('Changes rolled back');
end;
/
        
-- B2 Summary: Deletes an enrollment matching student and course ID variables, uses SQL%NOTFOUND 
-- to check if a row was affected and print the appropriate message, and rolls back the changes.

SET SERVEROUTPUT ON;

declare
    v_student_id   enrollments.student_id%TYPE := 1050; -- Change value here for second run (e.g., 105)
    v_course_id    enrollments.course_id%TYPE := 999;  -- Change value here for second run (e.g., 105)
begin
    -- Perform the DELETE statement matching both variables
    delete from enrollments
    where student_id = v_student_id
      and  course_id = v_course_id;
      
    -- Use SQL%NOTFOUND to check if any row was affected
    IF SQL%NOTFOUND THEN
        DBMS_OUTPUT.PUT_LINE('No enrollment found for student ' || v_student_id || ' in course ' || v_course_id);
    ELSE
        DBMS_OUTPUT.PUT_LINE('Enrollment removed');
    end if ;
    
    -- End run with ROLLBACK
    rollback;
end;
/
---- SECTION C: Open, Fetch, Close WITH %Rowtype

-- NAME: -Iranzi Fidele 29604
         --Manzi Dickson 29863

--- C1:Declares an explicit cursor for the 2024-09-01 student cohort ordered by GPA, 
-- uses OPEN, a basic LOOP with FETCH and %NOTFOUND, and CLOSE to print a numbered list, 
-- total student count, and manually calculated average GPA.

SET SERVEROUTPUT ON;

declare
    -- Declare explicit cursor
    cursor c_cohort IS
        select student_id, first_name || ' ' || last_name AS full_name, email, gpa
        from students
        where enrollment_date = DATE '2024-09-01'
        order by gpa DESC;
        
    -- Declare record variable using %ROWTYPE
    v_student      c_cohort%ROWTYPE;
    
    -- Variables for numbering, total count, and manual average calculation
    v_counter      NUMBER := 0;
    v_total_gpa    NUMBER := 0;
    v_avg_gpa      NUMBER := 0;
begin
    -- Open the explicit cursor
    open c_cohort;
    
    -- Basic loop to fetch records
    loop
        fetch c_cohort INTO v_student;
        EXIT WHEN c_cohort%NOTFOUND;
        
        v_counter := v_counter + 1;
        
        -- Accumulate total GPA for manual average calculation inside the loop
        -- Handle potential NULL GPAs by treating them as 0 or skipping if needed
        v_total_gpa := v_total_gpa + NVL(v_student.gpa, 0);
        
        -- Print the numbered list line matching the required format
        DBMS_OUTPUT.PUT_LINE(v_counter || '. ' || v_student.full_name || 
                             ' (' || v_student.student_id || ') | ' || 
                             v_student.email || ' | GPA ' || 
                             TO_CHAR(v_student.gpa, '99.0'));
    END LOOP;
    
    -- Close the explicit cursor
    CLOSE c_cohort;
    
    -- Calculate cohort's average GPA manually (preventing division by zero if cohort is empty)
    IF v_counter > 0 THEN
        v_avg_gpa := v_total_gpa / v_counter;
    ELSE
        v_avg_gpa := 0;
    END IF;
    
    -- Print total number of students and average GPA summary
    DBMS_OUTPUT.PUT_LINE('----------------------------------------');
    DBMS_OUTPUT.PUT_LINE('Total Students in Cohort: ' || v_counter);
    DBMS_OUTPUT.PUT_LINE('Cohort Average GPA: ' || TO_CHAR(v_avg_gpa, '99.0'));
END;
/
-- C2 Declares an explicit cursor over employees ordered by salary, checks %ISOPEN 
-- state before and after opening, uses %ROWCOUNT for line numbering and loop termination to print top 5 earners, 
-- prints final %ROWCOUNT value, closes the cursor, checks %ISOPEN a third time, and explains why %ROWCOUNT 
-- does not represent total table rows.

SET SERVEROUTPUT ON;

DECLARE
    -- Declare explicit cursor over employees ordered by salary descending
    CURSOR c_emp IS
        SELECT first_name || ' ' || last_name AS full_name, salary
        FROM employees
        ORDER BY salary DESC;
        
    v_emp          c_emp%ROWTYPE;
BEGIN
    -- 1. Before opening: check and print %ISOPEN state
    IF c_emp%ISOPEN THEN
        DBMS_OUTPUT.PUT_LINE('Cursor State Before Open: TRUE');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Cursor State Before Open: FALSE');
    END IF;
    
    -- Open the cursor
    OPEN c_emp;
    
    -- 2. After opening: check and print %ISOPEN state
    IF c_emp%ISOPEN THEN
        DBMS_OUTPUT.PUT_LINE('Cursor State After Open: TRUE');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Cursor State After Open: FALSE');
    END IF;
    
    DBMS_OUTPUT.PUT_LINE('--- Top 5 Earners ---');
    
    -- Loop using c_emp%ROWCOUNT to stop after 5 rows
    LOOP
        FETCH c_emp INTO v_emp;
        EXIT WHEN c_emp%NOTFOUND OR c_emp%ROWCOUNT > 5;
        
        -- Use c_emp%ROWCOUNT to number each line
        DBMS_OUTPUT.PUT_LINE(c_emp%ROWCOUNT || '. ' || v_emp.full_name || ' | Salary: ' || v_emp.salary);
    END LOOP;
    
    -- Print the value of %ROWCOUNT after the loop
    DBMS_OUTPUT.PUT_LINE('Value of %ROWCOUNT after loop: ' || c_emp%ROWCOUNT);
    
    -- Close the cursor
    CLOSE c_emp;
    
    -- 3. After closing: check and print %ISOPEN state a third time
    IF c_emp%ISOPEN THEN
        DBMS_OUTPUT.PUT_LINE('Cursor State After Close: TRUE');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Cursor State After Close: FALSE');
    END IF;
END;
/
























     
    