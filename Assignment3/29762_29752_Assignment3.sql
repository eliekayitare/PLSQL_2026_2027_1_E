--SECTIONA: Recap of Previous Chapters
-- TASK A1:Fetches ranked  full names, graded courses counts, averages, and max scores for students with an average score of 85 or higher.
-- Student: [ISANO MANYOVU Prince] | ID: [29762], [Iradukunda Pacifique] | ID: [29752]
-- ===========================================
select s.first_name || ' ' || s.last_name AS full_name,
COUNT(e.score) AS graded_courses, ROUND(AVG(e.score), 1) AS average_score,
MAX(e.score) AS highest_score, RANK() OVER (ORDER BY AVG(e.score) DESC) AS student_rank
FROM STUDENTS s JOIN ENROLLMENTS e ON s.student_id = e.student_id
WHERE e.score IS NOT NULL GROUP BY s.student_id, s.first_name, s.last_name
HAVING AVG(e.score) >= 85 ORDER BY student_rank; 

-- ===========================================
-- TASK A2:Iterates across course IDs 101 to 115 to evaluate seating capacity, print fill percentage metrics,
-- assign a demand classification, and tally total courses per category.
-- Student: [ISANO MANYOVU Prince] | ID: [29762], [Iradukunda Pacifique] | ID: [29752]
-- ===========================================
set serveroutput on;
DECLARE
    v_code COURSES.course_code%TYPE;
    v_credits COURSES.credits%TYPE;
    v_enrolled NUMBER;
    v_max_students COURSES.max_students%TYPE;
    v_fill_rate NUMBER;
    v_demand_label VARCHAR2(30);
    v_low_count NUMBER := 0;
    v_mod_count NUMBER := 0;
    v_high_count NUMBER := 0;
BEGIN
begin
FOR i IN 101 .. 115 LOOP
SELECT course_code, credits, max_students 
INTO v_code, v_credits, v_max_students
FROM COURSES  WHERE course_id = i;  
SELECT COUNT(*) 
INTO v_enrolled
FROM ENROLLMENTS  WHERE course_id = i;   
IF v_max_students > 0 THEN
v_fill_rate := ROUND((v_enrolled / v_max_students) * 100, 1);
ELSE
v_fill_rate := 0;
END IF;   
v_demand_label := CASE 
WHEN v_fill_rate < 20 THEN 'Low Demand'
WHEN v_fill_rate < 50 THEN 'Moderate Demand'
ELSE 'High Demand'
END;    
IF v_demand_label = 'Low Demand' THEN
v_low_count := v_low_count + 1;
ELSIF v_demand_label = 'Moderate Demand' THEN
v_mod_count := v_mod_count + 1;
ELSE
v_high_count := v_high_count + 1;
END IF;    
DBMS_OUTPUT.PUT_LINE('Course: ' || v_code || ' | Credits: ' || v_credits || 
              ' | Enrolled: ' || v_enrolled || ' | Fill Rate: ' || v_fill_rate || '% (' || v_demand_label || ')');
END LOOP;
EXCEPTION
WHEN NO_DATA_FOUND THEN
NULL;
END;
DBMS_OUTPUT.PUT_LINE('--- Summary Counts ---');
DBMS_OUTPUT.PUT_LINE('Low Demand Courses: ' || v_low_count);
DBMS_OUTPUT.PUT_LINE('Moderate Demand Courses: ' || v_mod_count);
DBMS_OUTPUT.PUT_LINE('High Demand Courses: ' || v_high_count);
END;
/