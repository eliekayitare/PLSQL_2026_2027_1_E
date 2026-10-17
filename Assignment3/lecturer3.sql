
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
     























     
    