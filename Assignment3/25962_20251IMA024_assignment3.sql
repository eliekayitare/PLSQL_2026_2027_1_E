-- INSY 8311 Assignment 3: Cursors and Advanced Data Processing
-- Student 1: Djamaladine Salim | ID: 25962
-- Student 2: Byiringiro Fred  | ID: 20251IMA024
-- Branch/file naming placeholder: 25962_20251IMA024_assignment3
-- Run against the lecturer-provided XEPDB1 schema. Verify column names first.



-- ===========================================================
-- TASK A1: 
-- ===========================================================
SET SERVEROUTPUT ON;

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
SET SERVEROUTPUT ON;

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

SET SERVEROUTPUT ON;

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

SET SERVEROUTPUT ON;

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
SET SERVEROUTPUT ON;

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
SET SERVEROUTPUT ON;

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


-- ===========================================================
-- TASK D1: 
-- ===========================================================
SET SERVEROUTPUT ON;

DECLARE
  CURSOR c_roster(p_id courses.course_id%TYPE) IS
    SELECT s.student_id,s.first_name||' '||s.last_name full_name,e.score,e.grade
    FROM enrollments e JOIN students s ON s.student_id=e.student_id
    WHERE e.course_id=p_id ORDER BY e.score DESC NULLS LAST,s.last_name,s.first_name;
  v_name courses.course_name%TYPE; n PLS_INTEGER; graded PLS_INTEGER; score_sum NUMBER;
BEGIN
  FOR c IN (SELECT column_value course_id FROM TABLE(sys.odcinumberlist(101,103,110))) LOOP
    SELECT course_name INTO v_name FROM courses WHERE course_id=c.course_id;
    DBMS_OUTPUT.PUT_LINE('===== '||v_name||' (Course '||c.course_id||') =====');
    n:=0; graded:=0; score_sum:=0;
    FOR r IN c_roster(c.course_id) LOOP
      n:=n+1; IF r.score IS NOT NULL THEN graded:=graded+1; score_sum:=score_sum+r.score; END IF;
      DBMS_OUTPUT.PUT_LINE(r.full_name||' ('||r.student_id||') | Score: '||
        CASE WHEN r.score IS NULL THEN 'Not graded' ELSE TO_CHAR(r.score,'FM990D0') END||' | Grade: '||NVL(r.grade,'N/A'));
    END LOOP;
    IF n=0 THEN DBMS_OUTPUT.PUT_LINE('No students enrolled');
    ELSE DBMS_OUTPUT.PUT_LINE('Students: '||n); DBMS_OUTPUT.PUT_LINE('Graded: '||graded);
      DBMS_OUTPUT.PUT_LINE('Average graded score: '||CASE WHEN graded=0 THEN 'N/A' ELSE TO_CHAR(ROUND(score_sum/graded,2),'FM990D00') END);
    END IF;
  END LOOP;
END;
/

-- ===========================================================
-- TASK D2: 
-- ===========================================================
SET SERVEROUTPUT ON;

DECLARE
  CURSOR c_depts IS SELECT department_id,department_name FROM departments ORDER BY department_name;
  CURSOR c_above(p_dept departments.department_name%TYPE,p_min employees.salary%TYPE) IS
    SELECT employee_id,first_name,last_name,salary FROM employees
    WHERE department=p_dept AND salary>p_min ORDER BY salary DESC,last_name,first_name;
  avg_salary NUMBER; staff_count PLS_INTEGER; listed PLS_INTEGER:=0;
BEGIN
  FOR d IN c_depts LOOP
    SELECT COUNT(*),AVG(salary) INTO staff_count,avg_salary FROM employees WHERE department=d.department_name;
    DBMS_OUTPUT.PUT_LINE('===== '||d.department_name||' =====');
    IF staff_count=0 THEN DBMS_OUTPUT.PUT_LINE('No staff in this department');
    ELSE FOR e IN c_above(d.department_name,avg_salary) LOOP
      listed:=listed+1;
      DBMS_OUTPUT.PUT_LINE(e.first_name||' '||e.last_name||' | Salary: '||e.salary||' | Above average by: '||ROUND(e.salary-avg_salary,2));
    END LOOP; END IF;
  END LOOP;
  DBMS_OUTPUT.PUT_LINE('Total employees listed: '||listed);
END;
/


-- ===========================================================
-- TASK E1: 
-- ===========================================================
SET SERVEROUTPUT ON;

DECLARE
  v_report VARCHAR2(20):='HONOURS'; -- change for each test
  rc SYS_REFCURSOR; sid students.student_id%TYPE; nm VARCHAR2(200);
  g students.gpa%TYPE; enrolled students.enrollment_date%TYPE; n PLS_INTEGER:=0;
BEGIN
  IF v_report='HONOURS' THEN
    OPEN rc FOR SELECT student_id,first_name||' '||last_name,gpa,enrollment_date FROM students WHERE gpa>=3.7 ORDER BY gpa DESC,student_id;
  ELSIF v_report='PROBATION' THEN
    OPEN rc FOR SELECT student_id,first_name||' '||last_name,gpa,enrollment_date FROM students WHERE gpa<3.0 ORDER BY gpa,student_id;
  ELSIF v_report='NEW_INTAKE' THEN
    OPEN rc FOR SELECT student_id,first_name||' '||last_name,gpa,enrollment_date FROM students WHERE enrollment_date>=DATE '2024-09-01' ORDER BY enrollment_date DESC,student_id;
  ELSE DBMS_OUTPUT.PUT_LINE('Unknown report type');
  END IF;
  IF v_report IN ('HONOURS','PROBATION','NEW_INTAKE') THEN
    LOOP FETCH rc INTO sid,nm,g,enrolled; EXIT WHEN rc%NOTFOUND; n:=n+1;
      DBMS_OUTPUT.PUT_LINE(sid||' | '||nm||' | GPA '||NVL(TO_CHAR(g,'FM990D00'),'N/A')||' | Enrolled '||TO_CHAR(enrolled,'YYYY-MM-DD'));
    END LOOP;
    DBMS_OUTPUT.PUT_LINE('Rows returned: '||rc%ROWCOUNT); CLOSE rc;
  END IF;
EXCEPTION WHEN OTHERS THEN IF rc%ISOPEN THEN CLOSE rc; END IF; RAISE;
END;
/


-- ===========================================================
-- TASK F1: 
-- ===========================================================
SET SERVEROUTPUT ON;

DECLARE
  CURSOR c_curve IS SELECT student_id,score,grade FROM enrollments
    WHERE course_id=101 AND score IS NOT NULL AND score<80 FOR UPDATE OF score,grade;
  new_score enrollments.score%TYPE; new_grade enrollments.grade%TYPE; n PLS_INTEGER:=0;
BEGIN
  FOR r IN c_curve LOOP
    new_score:=LEAST(r.score+3,100);
    new_grade:=CASE WHEN new_score>=90 THEN 'A' WHEN new_score>=80 THEN 'B'
                    WHEN new_score>=70 THEN 'C' WHEN new_score>=60 THEN 'D' ELSE 'F' END;
    UPDATE enrollments SET score=new_score,grade=new_grade WHERE CURRENT OF c_curve;
    n:=n+1;
    DBMS_OUTPUT.PUT_LINE('Student '||r.student_id||': '||r.score||' ('||NVL(r.grade,'N/A')||') -> '||new_score||' ('||new_grade||')');
  END LOOP;
  DBMS_OUTPUT.PUT_LINE('Enrollments curved: '||n); ROLLBACK; DBMS_OUTPUT.PUT_LINE('Changes rolled back');
END;
/



-- ===========================================================
-- TASK G1: 
-- ===========================================================
SET SERVEROUTPUT ON;

DECLARE
  CURSOR c_courses IS SELECT course_id,course_code,course_name,instructor,max_students
    FROM courses WHERE department='Computer Science' ORDER BY course_code;
  CURSOR c_enroll(p_id courses.course_id%TYPE) IS
    SELECT e.student_id,e.score,s.first_name||' '||s.last_name full_name
    FROM enrollments e JOIN students s ON s.student_id=e.student_id WHERE e.course_id=p_id ORDER BY e.student_id;
  cr c_courses%ROWTYPE; enrolled PLS_INTEGER; graded PLS_INTEGER; total_score NUMBER;
  min_score NUMBER; max_score NUMBER; avg_score NUMBER; label VARCHAR2(30);
  below_course PLS_INTEGER; courses_done PLS_INTEGER:=0; below_total PLS_INTEGER:=0;
  best_avg NUMBER:=-1; best_course VARCHAR2(250):='N/A';
BEGIN
  OPEN c_courses;
  LOOP
    FETCH c_courses INTO cr; EXIT WHEN c_courses%NOTFOUND; courses_done:=courses_done+1;
    enrolled:=0; graded:=0; total_score:=0; min_score:=NULL; max_score:=NULL;
    FOR r IN c_enroll(cr.course_id) LOOP
      enrolled:=enrolled+1;
      IF r.score IS NOT NULL THEN
        graded:=graded+1; total_score:=total_score+r.score;
        IF min_score IS NULL OR r.score<min_score THEN min_score:=r.score; END IF;
        IF max_score IS NULL OR r.score>max_score THEN max_score:=r.score; END IF;
      END IF;
    END LOOP;
    IF graded=0 THEN avg_score:=NULL; label:='No results yet';
    ELSE avg_score:=total_score/graded;
      label:=CASE WHEN avg_score>=85 THEN 'Strong' WHEN avg_score>=75 THEN 'Satisfactory' ELSE 'Needs Attention' END;
      IF avg_score>best_avg THEN best_avg:=avg_score; best_course:=cr.course_code||' - '||cr.course_name; END IF;
    END IF;
    DBMS_OUTPUT.PUT_LINE('================================================');
    DBMS_OUTPUT.PUT_LINE(cr.course_code||' - '||cr.course_name);
    DBMS_OUTPUT.PUT_LINE('Instructor: '||NVL(cr.instructor,'Not specified'));
    DBMS_OUTPUT.PUT_LINE('Enrolled: '||enrolled||'/'||cr.max_students||' | Graded: '||graded);
    DBMS_OUTPUT.PUT_LINE('Minimum: '||NVL(TO_CHAR(min_score,'FM990D0'),'N/A')||' | Maximum: '||NVL(TO_CHAR(max_score,'FM990D0'),'N/A'));
    DBMS_OUTPUT.PUT_LINE('Average: '||NVL(TO_CHAR(ROUND(avg_score,2),'FM990D00'),'N/A')||' | Performance: '||label);
    below_course:=0;
    IF avg_score IS NOT NULL THEN
      FOR r IN c_enroll(cr.course_id) LOOP
        IF r.score IS NOT NULL AND r.score<avg_score THEN
          below_course:=below_course+1; below_total:=below_total+1;
          DBMS_OUTPUT.PUT_LINE('Below average: '||r.full_name||' ('||r.student_id||') - '||r.score);
        END IF;
      END LOOP;
    END IF;
    IF below_course=0 THEN DBMS_OUTPUT.PUT_LINE('Below-average students: none');
    ELSE DBMS_OUTPUT.PUT_LINE('Below-average students in course: '||below_course); END IF;
  END LOOP;
  CLOSE c_courses;
  DBMS_OUTPUT.PUT_LINE('=============== SUMMARY ===============');
  DBMS_OUTPUT.PUT_LINE('Courses processed: '||courses_done);
  DBMS_OUTPUT.PUT_LINE('Highest-average course: '||best_course);
  DBMS_OUTPUT.PUT_LINE('Total below-average students found: '||below_total);
EXCEPTION WHEN OTHERS THEN IF c_courses%ISOPEN THEN CLOSE c_courses; END IF; RAISE;
END;
/
