-- INSY 8311 Assignment 3: Cursors and Advanced Data Processing
-- Student 1: Djamaladine Salim | ID: 25962
-- Student 2: Byiringiro Fred  | ID: 20251IMA024
-- Branch/file naming placeholder: 25962_PARTNER_ID_assignment3
-- Run against the lecturer-provided XEPDB1 schema. Verify column names first.

SET SERVEROUTPUT ON;

-- ===========================================================
-- TASK A1: 
-- ===========================================================
SET SERVEROUTPUT ON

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
SET SERVEROUTPUT ON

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


-- ===========================================================
-- TASK B1:
-- ===========================================================

SET SERVEROUTPUT ON

DECLARE v_rows PLS_INTEGER;
BEGIN
  UPDATE enrollments e SET e.status='Completed'
   WHERE e.score IS NOT NULL AND e.course_id IN
     (SELECT c.course_id FROM courses c WHERE c.department='Mathematics');
  v_rows:=SQL%ROWCOUNT;
  IF SQL%FOUND THEN DBMS_OUTPUT.PUT_LINE(v_rows||' enrollment(s) marked as Completed');
  ELSE DBMS_OUTPUT.PUT_LINE('No enrollments updated'); END IF;
  ROLLBACK; DBMS_OUTPUT.PUT_LINE('Changes rolled back');
END;
/

-- ===========================================================
-- TASK B2 Run 1:
-- ===========================================================

SET SERVEROUTPUT ON

DECLARE v_student_id enrollments.student_id%TYPE:=1050;
        v_course_id enrollments.course_id%TYPE:=999;
BEGIN
  DELETE FROM enrollments WHERE student_id=v_student_id AND course_id=v_course_id;
  IF SQL%NOTFOUND THEN DBMS_OUTPUT.PUT_LINE('No enrollment found for student '||v_student_id||' in course '||v_course_id);
  ELSE DBMS_OUTPUT.PUT_LINE('Enrollment removed'); END IF;
  ROLLBACK;
END;
/

-- TASK B2 Run 2: run separately with student 1050 and course 105
DECLARE v_student_id enrollments.student_id%TYPE:=1050;
        v_course_id enrollments.course_id%TYPE:=105;
BEGIN
  DELETE FROM enrollments WHERE student_id=v_student_id AND course_id=v_course_id;
  IF SQL%NOTFOUND THEN DBMS_OUTPUT.PUT_LINE('No enrollment found for student '||v_student_id||' in course '||v_course_id);
  ELSE DBMS_OUTPUT.PUT_LINE('Enrollment removed'); END IF;
  ROLLBACK;
END;
/


-- ===========================================================
-- TASK C1: 
-- ===========================================================
SET SERVEROUTPUT ON

DECLARE
  CURSOR c_cohort IS SELECT student_id,first_name||' '||last_name full_name,email,gpa
    FROM students WHERE enrollment_date=DATE '2024-09-01'
    ORDER BY gpa DESC NULLS LAST,student_id;
  r c_cohort%ROWTYPE; n PLS_INTEGER:=0; gpa_sum NUMBER:=0; gpa_n PLS_INTEGER:=0;
BEGIN
  OPEN c_cohort;
  LOOP
    FETCH c_cohort INTO r; EXIT WHEN c_cohort%NOTFOUND;
    n:=n+1; IF r.gpa IS NOT NULL THEN gpa_sum:=gpa_sum+r.gpa; gpa_n:=gpa_n+1; END IF;
    DBMS_OUTPUT.PUT_LINE(n||'. '||r.full_name||' ('||r.student_id||') | '||
      NVL(r.email,'No email')||' | GPA '||NVL(TO_CHAR(r.gpa,'FM990D0'),'N/A'));
  END LOOP;
  CLOSE c_cohort;
  DBMS_OUTPUT.PUT_LINE('Total students: '||n);
  DBMS_OUTPUT.PUT_LINE('Cohort average GPA: '||CASE WHEN gpa_n=0 THEN 'N/A' ELSE TO_CHAR(ROUND(gpa_sum/gpa_n,2),'FM990D00') END);
EXCEPTION WHEN OTHERS THEN IF c_cohort%ISOPEN THEN CLOSE c_cohort; END IF; RAISE;
END;
/

-- ===========================================================
-- TASK C2:
-- ===========================================================
SET SERVEROUTPUT ON

DECLARE
  CURSOR c_earners IS SELECT employee_id,first_name,last_name,salary FROM employees
    ORDER BY salary DESC NULLS LAST,employee_id;
  r c_earners%ROWTYPE;
BEGIN
  DBMS_OUTPUT.PUT_LINE('Cursor before OPEN: '||CASE WHEN c_earners%ISOPEN THEN 'OPEN' ELSE 'CLOSED' END);
  OPEN c_earners;
  DBMS_OUTPUT.PUT_LINE('Cursor after OPEN: '||CASE WHEN c_earners%ISOPEN THEN 'OPEN' ELSE 'CLOSED' END);
  LOOP
    FETCH c_earners INTO r; EXIT WHEN c_earners%NOTFOUND;
    DBMS_OUTPUT.PUT_LINE(c_earners%ROWCOUNT||'. '||r.first_name||' '||r.last_name||' | Salary: '||r.salary);
    EXIT WHEN c_earners%ROWCOUNT=5;
  END LOOP;
  DBMS_OUTPUT.PUT_LINE('Rows fetched: '||c_earners%ROWCOUNT);
  CLOSE c_earners;
  DBMS_OUTPUT.PUT_LINE('Cursor after CLOSE: '||CASE WHEN c_earners%ISOPEN THEN 'OPEN' ELSE 'CLOSED' END);
EXCEPTION WHEN OTHERS THEN IF c_earners%ISOPEN THEN CLOSE c_earners; END IF; RAISE;
END;
/