-- INSY 8311 Assignment 3: Cursors and Advanced Data Processing
-- Student 1: Djamaladine Salim | ID: 25962
-- Student 2: Byiringiro Fred  | ID: 20251IMA024
-- Branch/file naming placeholder: 25962_PARTNER_ID_assignment3
-- Run against the lecturer-provided XEPDB1 schema. Verify column names first.

SET SERVEROUTPUT ON;

-- ===========================================================
-- TASK A1: 
-- ===========================================================
SELECT s.first_name || ' ' || s.last_name AS full_name,
       COUNT(e.score) AS graded_courses,
       ROUND(AVG(e.score), 1) AS average_score,
       MAX(e.score) AS highest_score,
       RANK() OVER (ORDER BY AVG(e.score) DESC) AS performance_rank
FROM students s JOIN enrollments e ON e.student_id = s.student_id
WHERE e.score IS NOT NULL
GROUP BY s.student_id, s.first_name, s.last_name
HAVING AVG(e.score) >= 85
ORDER BY performance_rank, full_name;

-- ===========================================================
-- TASK A2:
-- ===========================================================
DECLARE
  v_code courses.course_code%TYPE; v_credits courses.credits%TYPE;
  v_capacity courses.max_students%TYPE; v_enrolled PLS_INTEGER;
  v_rate NUMBER; v_label VARCHAR2(30);
  v_low PLS_INTEGER:=0; v_moderate PLS_INTEGER:=0; v_high PLS_INTEGER:=0;
BEGIN
  FOR i IN 101..115 LOOP
    SELECT c.course_code,c.credits,c.max_students,
           (SELECT COUNT(*) FROM enrollments e WHERE e.course_id=c.course_id)
      INTO v_code,v_credits,v_capacity,v_enrolled
      FROM courses c WHERE c.course_id=i;
    v_rate:=CASE WHEN NVL(v_capacity,0)=0 THEN 0
                 ELSE ROUND(v_enrolled/v_capacity*100,1) END;
    v_label:=CASE WHEN v_rate<20 THEN 'Low Demand'
                  WHEN v_rate<50 THEN 'Moderate Demand'
                  ELSE 'High Demand' END;
    IF v_label='Low Demand' THEN v_low:=v_low+1;
    ELSIF v_label='Moderate Demand' THEN v_moderate:=v_moderate+1;
    ELSE v_high:=v_high+1; END IF;
    DBMS_OUTPUT.PUT_LINE(v_code||' | Credits: '||v_credits||' | Enrolled: '||
      v_enrolled||'/'||v_capacity||' | Fill: '||TO_CHAR(v_rate,'FM990.0')||'% | '||v_label);
  END LOOP;
  DBMS_OUTPUT.PUT_LINE('Low Demand courses: '||v_low);
  DBMS_OUTPUT.PUT_LINE('Moderate Demand courses: '||v_moderate);
  DBMS_OUTPUT.PUT_LINE('High Demand courses: '||v_high);
END;
/