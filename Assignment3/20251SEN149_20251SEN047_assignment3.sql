-- ===========================================
-- TASK A1: SQL - Student Performance Ranking
-- Student 1: Mugisha Francois | ID: 20251SEN149
-- Student 2: Niwe Timee       | ID: 20251SEN047
-- ===========================================

SELECT s.first_name || ' ' || s.last_name as full_name,count(e.student_id) as graded_courses,
round(avg(e.score),1) as avg_score,max(e.score) as highest_score,
rank() over(order by avg(e.score) desc ) as rank

from students s 
join enrollments e on s.student_id=e.student_id and e.score is not null

group by s.first_name || ' ' || s.last_name
having avg(e.score)>=85
order by rank;



-- ===========================================
-- TASK A2: PL/SQL Fundamentals - Course Fill Rate
-- Student 1: Mugisha Francois | ID: 20251SEN149
-- Student 2: Niwe Timee       | ID: 20251SEN047
-- ===========================================

-- Process each course from 101 to 115 and classify its fill rate.


set serveroutput on
DECLARE
    v_course_code    COURSES.course_code%TYPE;
    v_credits        COURSES.credits%TYPE;
    v_max_students   COURSES.max_students%TYPE;
    v_enrolled       NUMBER;
    v_fill_rate      NUMBER;
    v_demand         VARCHAR2(20);
BEGIN
    FOR i IN 101..115 LOOP
        SELECT course_code, credits, max_students
        INTO v_course_code, v_credits, v_max_students
        FROM COURSES
        WHERE course_id = i;

        SELECT COUNT(*)
        INTO v_enrolled
        FROM ENROLLMENTS
        WHERE course_id = i;

        v_fill_rate := (v_enrolled / v_max_students) * 100;

        CASE
            WHEN v_fill_rate < 20 THEN
                v_demand := 'Low Demand';
            WHEN v_fill_rate < 50 THEN
                v_demand := 'Moderate Demand';
            ELSE
                v_demand := 'High Demand';
        END CASE;

        DBMS_OUTPUT.PUT_LINE(
            'Course: ' || v_course_code ||
            ' | Credits: ' || v_credits ||
            ' | Enrolled: ' || v_enrolled ||
            ' | Fill Rate: ' || ROUND(v_fill_rate, 1) || '%' ||
            ' | ' || v_demand
        );
    END LOOP;
END;
/



-- ===========================================
-- TASK B1: SQL%ROWCOUNT and SQL%FOUND
-- Student 1: Mugisha Francois | ID: 20251SEN149
-- Student 2: Niwe Timee       | ID: 20251SEN047
-- ===========================================
-- Mark graded Mathematics enrollments as Completed.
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
        DBMS_OUTPUT.PUT_LINE(SQL%ROWCOUNT || ' enrollment(s) marked as Completed');
    ELSE
        DBMS_OUTPUT.PUT_LINE('No enrollments updated');
    END IF;
    ROLLBACK;
    DBMS_OUTPUT.PUT_LINE('Changes rolled back');
END;
/



-- ===========================================
-- TASK B2: SQL%NOTFOUND
-- Student 1: Mugisha Francois | ID: 20251SEN149
-- Student 2: Niwe Timee       | ID: 20251SEN047
-- ===========================================
-- Delete a specific enrollment and check whether a row was deleted.
DECLARE
    v_student_id NUMBER := 1050;
    v_course_id NUMBER := 999;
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
-- TASK C2: Cursor Attributes
-- Student 1: Mugisha Francois | ID: 20251SEN149
-- Student 2: Niwe Timee       | ID: 20251SEN047
-- ===========================================
DECLARE
  CURSOR c IS
    SELECT employee_id, first_name||' '||last_name name, salary
    FROM employees ORDER BY salary DESC;
  r c%ROWTYPE;
BEGIN
  DBMS_OUTPUT.PUT_LINE('Before OPEN: '||CASE WHEN c%ISOPEN THEN 'TRUE' ELSE 'FALSE' END);
  OPEN c;
  DBMS_OUTPUT.PUT_LINE('After OPEN: '||CASE WHEN c%ISOPEN THEN 'TRUE' ELSE 'FALSE' END);
  LOOP
    FETCH c INTO r;
    EXIT WHEN c%NOTFOUND OR c%ROWCOUNT > 5;
    DBMS_OUTPUT.PUT_LINE(c%ROWCOUNT||'. '||r.name||' | '||r.salary);
  END LOOP;
  DBMS_OUTPUT.PUT_LINE('Rows fetched: '||c%ROWCOUNT);
  CLOSE c;
  DBMS_OUTPUT.PUT_LINE('After CLOSE: '||CASE WHEN c%ISOPEN THEN 'TRUE' ELSE 'FALSE' END);
END;
/



-- ===========================================
-- TASK D1: Course Roster
-- Student 1: Mugisha Francois | ID: 20251SEN149
-- Student 2: Niwe Timee       | ID: 20251SEN047
-- ===========================================

DECLARE
  CURSOR c(p_id NUMBER) IS
    SELECT s.first_name||' '||s.last_name name, e.score
    FROM students s JOIN enrollments e ON s.student_id=e.student_id
    WHERE e.course_id=p_id
    ORDER BY e.score DESC NULLS LAST;
  n NUMBER; g NUMBER; total NUMBER;
BEGIN
  FOR x IN (SELECT 101 id FROM dual UNION ALL
            SELECT 103 FROM dual UNION ALL
            SELECT 110 FROM dual) LOOP
    n:=0; g:=0; total:=0;
    FOR r IN c(x.id) LOOP
      n:=n+1;
      IF r.score IS NULL THEN
        DBMS_OUTPUT.PUT_LINE(r.name||' | Not graded');
      ELSE
        g:=g+1; total:=total+r.score;
        DBMS_OUTPUT.PUT_LINE(r.name||' | '||r.score);
      END IF;
    END LOOP;
    IF n=0 THEN
      DBMS_OUTPUT.PUT_LINE('No students enrolled');
    ELSE
      DBMS_OUTPUT.PUT_LINE('Students: '||n||
        ' | Graded: '||g||' | Average: '||ROUND(total/g,1));
    END IF;
  END LOOP;
END;
/



-- ===========================================
-- TASK D2: Parameterized Cursor
-- Student 1: Mugisha Francois | ID: 20251SEN149
-- Student 2: Niwe Timee       | ID: 20251SEN047
-- ===========================================
DECLARE
  CURSOR c_dept IS
    SELECT department_name
    FROM departments;
  CURSOR c_emp(p_dept VARCHAR2, p_avg NUMBER) IS
    SELECT first_name||' '||last_name name, salary
    FROM employees
    WHERE department=p_dept AND salary>p_avg;
  v_avg NUMBER;
  n NUMBER:=0;
  d_count NUMBER;
BEGIN
  FOR d IN c_dept LOOP
    d_count:=0;
    SELECT AVG(salary) INTO v_avg
    FROM employees
    WHERE department=d.department_name;
    DBMS_OUTPUT.PUT_LINE(d.department_name||' | Avg: '||ROUND(v_avg,2));
    FOR e IN c_emp(d.department_name,v_avg) LOOP
      d_count:=d_count+1;
      n:=n+1;
      DBMS_OUTPUT.PUT_LINE(
        e.name||' | '||e.salary||
        ' | Above Avg: '||ROUND(e.salary-v_avg,2)
      );
    END LOOP;
    IF d_count=0 THEN
      DBMS_OUTPUT.PUT_LINE('No staff above average');
    END IF;
  END LOOP;
  DBMS_OUTPUT.PUT_LINE('Total employees listed: '||n);
END;
/



-- ===========================================
-- TASK E1: SYS_REFCURSOR Report
-- Student 1: Mugisha Francois | ID: 20251SEN149
-- Student 2: Niwe Timee       | ID: 20251SEN047
-- ===========================================
DECLARE
  v_report VARCHAR2(20) := 'HONOURS';
  v_cur SYS_REFCURSOR;
  v_id students.student_id%TYPE;
  v_name VARCHAR2(100);
  v_gpa students.gpa%TYPE;
  v_date students.enrollment_date%TYPE;
BEGIN
  IF v_report='HONOURS' THEN
    OPEN v_cur FOR
      SELECT student_id, first_name||' '||last_name, gpa, enrollment_date
      FROM students WHERE gpa>=3.5;
  ELSIF v_report='PROBATION' THEN
    OPEN v_cur FOR
      SELECT student_id, first_name||' '||last_name, gpa, enrollment_date
      FROM students WHERE gpa<2.0;
  ELSIF v_report='NEW_INTAKE' THEN
    OPEN v_cur FOR
      SELECT student_id, first_name||' '||last_name, gpa, enrollment_date
      FROM students WHERE enrollment_date=DATE '2024-09-01';
  ELSE
    DBMS_OUTPUT.PUT_LINE('Unknown report');
    RETURN;
  END IF;
  LOOP
    FETCH v_cur INTO v_id,v_name,v_gpa,v_date;
    EXIT WHEN v_cur%NOTFOUND;
    DBMS_OUTPUT.PUT_LINE(
      v_id||' | '||v_name||' | GPA: '||v_gpa||' | '||v_date
    );
  END LOOP;
  DBMS_OUTPUT.PUT_LINE('Rows: '||v_cur%ROWCOUNT);
  CLOSE v_cur;
END;
/



-- ===========================================
-- TASK F1: Cursor FOR UPDATE
-- Student 1: Mugisha Francois | ID: 20251SEN149
-- Student 2: Niwe Timee       | ID: 20251SEN047
-- ===========================================
DECLARE
  CURSOR c IS
    SELECT score, grade
    FROM enrollments
    WHERE course_id=101 AND score<80
    FOR UPDATE OF score, grade;
  v_score NUMBER;
  v_grade CHAR(1);
  n NUMBER:=0;
BEGIN
  FOR r IN c LOOP
    v_score:=LEAST(r.score+3,100);
    IF v_score>=90 THEN v_grade:='A';
    ELSIF v_score>=80 THEN v_grade:='B';
    ELSIF v_score>=70 THEN v_grade:='C';
    ELSIF v_score>=60 THEN v_grade:='D';
    ELSE v_grade:='F';
    END IF;
    UPDATE enrollments
    SET score=v_score, grade=v_grade
    WHERE CURRENT OF c;
    DBMS_OUTPUT.PUT_LINE(r.score||' -> '||v_score||' | Grade: '||v_grade);
    n:=n+1;
  END LOOP;
  DBMS_OUTPUT.PUT_LINE('Students updated: '||n);
  ROLLBACK;
  DBMS_OUTPUT.PUT_LINE('Changes rolled back');
END;
/



-- ===========================================
-- TASK G1: Computer Science Performance Report
-- Student 1: Mugisha Francois | ID: 20251SEN149
-- Student 2: Niwe Timee       | ID: 20251SEN047
-- ===========================================

DECLARE
  CURSOR c_course IS
    SELECT course_id, course_code, course_name, instructor, max_students
    FROM courses
    WHERE department='Computer Science'
    ORDER BY course_code;
  CURSOR c_enroll(p_id NUMBER) IS
    SELECT s.first_name||' '||s.last_name name, e.score
    FROM students s
    JOIN enrollments e ON s.student_id=e.student_id
    WHERE e.course_id=p_id;
  v_id courses.course_id%TYPE;
  v_code courses.course_code%TYPE;
  v_name courses.course_name%TYPE;
  v_instructor courses.instructor%TYPE;
  v_capacity courses.max_students%TYPE;
  v_count NUMBER;
  v_graded NUMBER;
  v_total NUMBER;
  v_min NUMBER;
  v_max NUMBER;
  v_avg NUMBER;
  v_label VARCHAR2(20);
  v_courses NUMBER:=0;
  v_below NUMBER:=0;
  v_highest NUMBER:=-1;
  v_high_code VARCHAR2(20);
BEGIN
  OPEN c_course;
  LOOP
    FETCH c_course INTO v_id,v_code,v_name,v_instructor,v_capacity;
    EXIT WHEN c_course%NOTFOUND;
    v_courses:=v_courses+1;
    v_count:=0;
    v_graded:=0;
    v_total:=0;
    v_min:=NULL;
    v_max:=NULL;
    DBMS_OUTPUT.PUT_LINE('--------------------------------');
    DBMS_OUTPUT.PUT_LINE(v_code||' | '||v_name);
    DBMS_OUTPUT.PUT_LINE('Instructor: '||v_instructor);
    FOR r IN c_enroll(v_id) LOOP
      v_count:=v_count+1;
      IF r.score IS NOT NULL THEN
        v_graded:=v_graded+1;
        v_total:=v_total+r.score;
        IF v_min IS NULL OR r.score<v_min THEN v_min:=r.score; END IF;
        IF v_max IS NULL OR r.score>v_max THEN v_max:=r.score; END IF;
      END IF;
    END LOOP;
    DBMS_OUTPUT.PUT_LINE('Enrolled: '||v_count||' / '||v_capacity);
    DBMS_OUTPUT.PUT_LINE('Graded: '||v_graded);
    IF v_graded=0 THEN
      DBMS_OUTPUT.PUT_LINE('No results yet');
    ELSE
      v_avg:=v_total/v_graded;
      IF v_avg>=85 THEN
        v_label:='Strong';
      ELSIF v_avg>=75 THEN
        v_label:='Satisfactory';
      ELSE
        v_label:='Needs Attention';
      END IF;
      DBMS_OUTPUT.PUT_LINE('Min: '||v_min||
                           ' | Max: '||v_max||
                           ' | Avg: '||ROUND(v_avg,1));
      DBMS_OUTPUT.PUT_LINE('Performance: '||v_label);
      IF v_avg>v_highest THEN
        v_highest:=v_avg;
        v_high_code:=v_code;
      END IF;
      FOR r IN c_enroll(v_id) LOOP
        IF r.score IS NOT NULL AND r.score<v_avg THEN
          DBMS_OUTPUT.PUT_LINE('Below Avg: '||r.name||' | '||r.score);
          v_below:=v_below+1;
        END IF;
      END LOOP;
    END IF;
  END LOOP;
  CLOSE c_course;
  DBMS_OUTPUT.PUT_LINE('================================');
  DBMS_OUTPUT.PUT_LINE('Courses processed: '||v_courses);
  DBMS_OUTPUT.PUT_LINE('Highest average: '||v_high_code||
                       ' | '||ROUND(v_highest,1));
  DBMS_OUTPUT.PUT_LINE('Total below-average students: '||v_below);
END;
/