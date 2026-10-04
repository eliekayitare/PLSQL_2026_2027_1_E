--TASK A1: Department Summary Query
--Student: CYUSA Salim ID: 29677
SELECT
d.department_name,
d.location,
COUNT(e.employee_id) AS number_of_employees,
NVL(SUM(e.salary), 0) AS total_salary_bill,
ROUND(NVL(AVG(e.salary), 0), 2) AS average_salary,
(
SELECT COUNT(*)
FROM courses c
WHERE c.department = d.department_name
) AS number_of_courses
FROM departments d
LEFT JOIN employees e
ON e.department = d.department_name
GROUP BY d.department_name, d.location
ORDER BY total_salary_bill DESC;

--TASK A2: Department Summary Query
--Student: CYUSA Salim ID: 29677
SELECT
d.department_name,
d.location,
COUNT(e.employee_id) AS number_of_employees,
NVL(SUM(e.salary), 0) AS total_salary_bill,
ROUND(NVL(AVG(e.salary), 0), 2) AS average_salary,
(
SELECT COUNT(*)
FROM courses c
WHERE c.department = d.department_name
) AS number_of_courses
FROM departments d
LEFT JOIN employees e
ON e.department = d.department_name
GROUP BY d.department_name, d.location
ORDER BY total_salary_bill DESC;

--TASK B1:  Variables and DBMS_OUTPUT
--Student: CYUSA Salim ID: 29677
SET SERVEROUTPUT ON;
DECLARE
v_course_name VARCHAR2(100);
v_credits NUMBER(1);
v_start_date DATE;
v_heavy_course BOOLEAN;
BEGIN
v_course_name := 'Database Management Systems';
v_credits := 4;
v_start_date := DATE '2024-09-01';
v_heavy_course := v_credits >= 3;
DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_name);
DBMS_OUTPUT.PUT_LINE('Credits: ' || v_credits);
DBMS_OUTPUT.PUT_LINE('Semester Start: ' ||
TO_CHAR(v_start_date, 'DD-MON-YY'));
IF v_heavy_course THEN
DBMS_OUTPUT.PUT_LINE('Heavy Course: TRUE');
ELSE
DBMS_OUTPUT.PUT_LINE('Heavy Course: FALSE');
END IF;
END;
/
--TASK B2:SELECT INTO with %TYPE.
--Student: CYUSA Salim ID: 29677
SET SERVEROUTPUT ON  
DECLARE
  v_course_name  courses.course_name%TYPE;   
  v_instructor   courses.instructor%TYPE;
  v_credits      courses.credits%TYPE;
  v_max_students courses.max_students%TYPE;
BEGIN
  SELECT course_name, instructor, credits, max_students
  INTO v_course_name, v_instructor, v_credits, v_max_students
  FROM   courses
  WHERE course_id = 110;                  

  DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_name);
  DBMS_OUTPUT.PUT_LINE('Instructor: ' || v_instructor);
  DBMS_OUTPUT.PUT_LINE('Credits: ' || v_credits);
  DBMS_OUTPUT.PUT_LINE('Max Students: ' || v_max_students);

  IF v_max_students <= 25 THEN                   
    DBMS_OUTPUT.PUT_LINE('Limited seats available!');
  END IF;
END;
/  

--TASK B3: %ROWTYPE.
--Student: CYUSA Salim ID: 29677
SET SERVEROUTPUT ON
DECLARE
  v_emp    employees%ROWTYPE;            
  v_years  NUMBER;
BEGIN
  SELECT * INTO v_emp                
  FROM   employees
  WHERE  employee_id = 22;        

  v_years := TRUNC(MONTHS_BETWEEN(SYSDATE, v_emp.hire_date) / 12);   

  DBMS_OUTPUT.PUT_LINE('Full Name: ' || v_emp.first_name || ' ' || v_emp.last_name);         
  DBMS_OUTPUT.PUT_LINE('Department: ' || v_emp.department);
  DBMS_OUTPUT.PUT_LINE('Salary: ' || v_emp.salary);
  DBMS_OUTPUT.PUT_LINE('Hire Year: ' || EXTRACT(YEAR FROM v_emp.hire_date));   
  DBMS_OUTPUT.PUT_LINE('Years of Service: ' || v_years);
END;
/


--TASK C1: Employee Commission Checker.
--Student: CYUSA Salim ID:29677
SET SERVEROUTPUT ON
DECLARE
  v_emp       employees%ROWTYPE;
  v_total  employees.salary%TYPE;
BEGIN
  SELECT * INTO v_emp FROM employees WHERE employee_id = 1;    

  IF v_emp.commission_pct IS NOT NULL AND v_emp.salary>80000 THEN                                      
    DBMS_OUTPUT.PUT_LINE('High-value manager with commission');
  ELSIF v_emp.commission_pct IS NOT NULL AND v_emp.salary<=80000 THEN                                   
    DBMS_OUTPUT.PUT_LINE('Manager with commission, standard tier');
  ELSIF v_emp.commission_pct IS NULL AND v_emp.salary>90000 THEN                                    
    DBMS_OUTPUT.PUT_LINE('Senior employee, consider adding a commission incentive');
  ELSE
    DBMS_OUTPUT.PUT_LINE('Standard employee profile');
  END IF;

  v_total := v_emp.salary + (v_emp.salary * NVL(v_emp.commission_pct, 0));                                         
  DBMS_OUTPUT.PUT_LINE('Total potential earnings: ' || v_total );
END;
/

--TASK C2: Course Availability Check.
--Student: CYUSA Salim ID:29677
SET SERVEROUTPUT ON
DECLARE
  v_course    courses%ROWTYPE;
  v_enrolled  NUMBER;
  v_status    VARCHAR2(60);
  v_max_students courses.max_students%TYPE;
BEGIN
  SELECT * INTO v_course FROM courses WHERE course_id = 103;      

  SELECT COUNT(*) INTO v_enrolled
  FROM   enrollments
  WHERE  course_id = v_course.course_id;                                        

  IF v_enrolled < v_course.max_students*0.5 THEN                                                
    v_status := 'Open, plenty of seats available';
  ELSIF v_enrolled <= v_course.max_students *0.8 THEN                                              
    v_status := 'Filling up, limited seats';
  ELSIF v_enrolled < v_course.max_students THEN                                              
    v_status := 'Almost full, enroll soon';
  ELSE
    v_status := 'FULL, enrollment closed';
  END IF;
DBMS_OUTPUT.PUT_LINE('Course:' || v_course.course_name);
DBMS_OUTPUT.PUT_LINE('Capacity:' || v_course.max_students);
DBMS_OUTPUT.PUT_LINE('Enrolled:' || v_enrolled);
DBMS_OUTPUT.PUT_LINE('Status:' || v_status);
END;
/

--TASK C3: Student Age Check
--Student: CYUSA Salim ID: 29677
SET SERVEROUTPUT ON
DECLARE
  v_stu  students%ROWTYPE;
  v_age  NUMBER;
BEGIN
  SELECT * INTO v_stu FROM students WHERE student_id = 1020;   

  v_age := TRUNC(MONTHS_BETWEEN(SYSDATE, v_stu.date_of_birth) / 12);          
  IF v_age < 18 THEN                                                 
    DBMS_OUTPUT.PUT_LINE('Minor student, parental consent required');
  ELSIF v_age <= 25  THEN                                             
    DBMS_OUTPUT.PUT_LINE('Traditional student age');
  ELSE
    DBMS_OUTPUT.PUT_LINE('Mature student, eligible for the evening program');
  END IF;

  IF EXTRACT(YEAR FROM v_stu.enrollment_date) = 2023 THEN                     
    DBMS_OUTPUT.PUT_LINE('First-year cohort (2023)');
  ELSE
    DBMS_OUTPUT.PUT_LINE('Joined in ' || EXTRACT(YEAR FROM v_stu.enrollment_date));                
  END IF;
DBMS_OUTPUT.PUT_LINE('Student: ' || v_stu.first_name || ' ' || v_stu.last_name);
DBMS_OUTPUT.PUT_LINE('Age: ' || v_age);
END;
/

--TASK D1: Score to Grade Conversion
--Student: CYUSA Salim ID: 29677
SET SERVEROUTPUT ON
DECLARE
  v_score     enrollments.score%TYPE;       
  v_stored    enrollments.grade%TYPE;
  v_computed  VARCHAR2(20);
BEGIN
  SELECT score ,grade INTO v_score, v_stored
  FROM   enrollments
  WHERE  enrollment_id= 5;                                            

  CASE
    WHEN v_score IS NULL THEN v_computed := 'Not yet graded';            
    WHEN v_score >=90 THEN v_computed := 'A';                         
    WHEN v_score >= 80 THEN v_computed := 'B';
    WHEN v_score >=70 THEN v_computed := 'C';
    WHEN v_score >= 60 THEN v_computed := 'D';
    ELSE            v_computed := 'F';
  END CASE;
DBMS_OUTPUT.PUT_LINE('Score: '          || NVL(TO_CHAR(v_score), 'NULL'));
DBMS_OUTPUT.PUT_LINE('Stored grade: '   || NVL(v_stored, 'NULL'));
DBMS_OUTPUT.PUT_LINE('Computed grade: ' || v_computed);
 IF v_computed = NVL(v_stored, 'Not yet graded') THEN
    DBMS_OUTPUT.PUT_LINE('Grade match: YES');
ELSE
    DBMS_OUTPUT.PUT_LINE('Grade match: NO (stored ' || v_stored ||
                         ', computed ' || v_computed || ')');
  END IF;
END;
/

--TASK D2: Department Building Codes
--Student: CYUSA Salim ID: 29677
SET SERVEROUTPUT ON
DECLARE
  v_dept    departments%ROWTYPE;
  v_code    VARCHAR2(40);
  v_status  VARCHAR2(30);
BEGIN
  SELECT * INTO v_dept
  FROM   departments
  WHERE  department_name = 'Computer Science';
  CASE v_dept.department_name
    WHEN 'Computer Science' THEN v_code := 'BLD-CS | ICT Wing';
    WHEN 'Mathematics'      THEN v_code := 'BLD-MT | Science Wing';
    WHEN 'Business'         THEN v_code := 'BLD-BS | Commerce Wing';
    WHEN 'Engineering'      THEN v_code := 'BLD-EN | Technical Wing';
    WHEN 'Psychology'       THEN v_code := 'BLD-PS | Humanities Wing';
    ELSE                         v_code := 'BLD-GN | General Wing';
  END CASE;
  v_status := CASE
                WHEN v_dept.budget > 600000  THEN 'Well Funded'
                WHEN v_dept.budget >= 400000 THEN 'Adequately Funded'
                ELSE                              'Underfunded'
              END;

  DBMS_OUTPUT.PUT_LINE('Department: ' || v_dept.department_name);
  DBMS_OUTPUT.PUT_LINE('Building: '   || v_code);
  DBMS_OUTPUT.PUT_LINE('Budget: RWF ' || TO_CHAR(v_dept.budget, '999,999,999'));
  DBMS_OUTPUT.PUT_LINE('Status: '     || v_status);
END;
/
--TASK D3: Job Title Rank.
--Student: CYUSA Salim ID:29677

SET SERVEROUTPUT ON
DECLARE
  v_emp        employees%ROWTYPE;
  v_rank_no    NUMBER(1);
  v_rank_title VARCHAR2(30);
BEGIN
  SELECT * INTO v_emp
  FROM   employees
  WHERE  employee_id = 14;
  CASE
    WHEN v_emp.job_title = 'Full Professor' THEN
      v_rank_no := 1; v_rank_title := 'Senior Academic';
    WHEN v_emp.job_title = 'Associate Professor' THEN
      v_rank_no := 2; v_rank_title := 'Mid Academic';
    WHEN v_emp.job_title = 'Assistant Professor' THEN
      v_rank_no := 3; v_rank_title := 'Junior Academic';
    WHEN v_emp.job_title LIKE '%Developer%' OR v_emp.job_title LIKE '%Engineer%' THEN
      v_rank_no := 4; v_rank_title := 'Technical Staff';
    WHEN v_emp.job_title LIKE '%Admin%' OR v_emp.job_title LIKE '%Coordinator%' THEN
      v_rank_no := 5; v_rank_title := 'Administrative Staff';
    ELSE
      v_rank_no := 6; v_rank_title := 'General Staff';
  END CASE;

  DBMS_OUTPUT.PUT_LINE('Employee: '    || v_emp.first_name || ' ' || v_emp.last_name);
  DBMS_OUTPUT.PUT_LINE('Job Title: '   || v_emp.job_title);
  DBMS_OUTPUT.PUT_LINE('Rank Number: ' || v_rank_no);
  DBMS_OUTPUT.PUT_LINE('Rank Title: '  || v_rank_title);
  DBMS_OUTPUT.PUT_LINE('Salary: '      || v_emp.salary);
  IF v_rank_no <= 2 AND v_emp.salary < 100000 THEN
    DBMS_OUTPUT.PUT_LINE('Promotion eligible');
  ELSE
    DBMS_OUTPUT.PUT_LINE('Not eligible for promotion yet');
  END IF;
END;
/

--TASK E1: Basic LOOP, Tuition Fee Calculator
--Student: CYUSA Salim ID: 29677

SET SERVEROUTPUT ON;
DECLARE
c_rate CONSTANT NUMBER := 150000; -- tuition per credit
v_course_id courses.course_id%TYPE := 101;
v_name courses.course_name%TYPE;
v_credits courses.credits%TYPE;
v_total_credits NUMBER := 0;
v_total_tuition NUMBER := 0;
BEGIN
LOOP
SELECT course_name, credits
INTO v_name, v_credits
FROM courses
WHERE course_id = v_course_id;
v_total_credits := v_total_credits + v_credits;
v_total_tuition := v_total_credits * c_rate;
DBMS_OUTPUT.PUT_LINE('Added: ' || v_name || ' (' || v_credits || ')' || ' | Total: ' || v_total_credits ||
' credits | RWF ' ||
TO_CHAR(v_total_tuition, '999,999,999'));
EXIT WHEN v_total_credits >= 15;
v_course_id := v_course_id + 1;
END LOOP;
DBMS_OUTPUT.PUT_LINE(' ');
DBMS_OUTPUT.PUT_LINE('Final Total Credits: ' || v_total_credits);
DBMS_OUTPUT.PUT_LINE('Final Tuition: RWF ' ||
TO_CHAR(v_total_tuition, '999,999,999'));
DBMS_OUTPUT.PUT_LINE('Average Cost Per Credit: RWF ' ||
TO_CHAR(v_total_tuition / v_total_credits,
'999,999,999.99'));
END;
/
-- TASK E2: WHILE Loop, Department Salary Report
-- Student: CYUSA Salim ID: 29677
SET SERVEROUTPUT ON;
DECLARE
CURSOR c_cs IS
SELECT first_name, last_name, salary
FROM employees
WHERE department = 'Computer Science';
v_first employees.first_name%TYPE;
v_last employees.last_name%TYPE;
v_salary employees.salary%TYPE;
v_count NUMBER := 0;
v_total NUMBER := 0;
v_high NUMBER := 0;
v_low NUMBER := 0;
v_max_sal NUMBER := 0;
v_max_name VARCHAR2(100);
v_avg NUMBER;
BEGIN
OPEN c_cs;
FETCH c_cs INTO v_first, v_last, v_salary;
WHILE c_cs%FOUND LOOP 
v_count := v_count + 1;
v_total := v_total + v_salary;
IF v_salary > 75000 THEN
v_high := v_high + 1;
END IF;
IF v_salary < 65000 THEN
v_low := v_low + 1;
END IF;
IF v_salary > v_max_sal THEN
v_max_sal := v_salary;
v_max_name := v_first || ' ' || v_last;
END IF;
FETCH c_cs INTO v_first, v_last, v_salary;
END LOOP;
CLOSE c_cs;
IF v_count > 0 THEN
v_avg := v_total / v_count;
ELSE
v_avg := 0;
END IF;
DBMS_OUTPUT.PUT_LINE('===== Computer Science Salary Report =====');
DBMS_OUTPUT.PUT_LINE('Total Employees: ' || v_count);
DBMS_OUTPUT.PUT_LINE('Total Salary Bill: RWF ' || TO_CHAR(v_total,'999,999,999'));
DBMS_OUTPUT.PUT_LINE('Average Salary: RWF ' || TO_CHAR(v_avg,'999,999,999.99'));
DBMS_OUTPUT.PUT_LINE('High Earners (>75k): ' || v_high);
DBMS_OUTPUT.PUT_LINE('Low Earners (<65k): ' || v_low);
DBMS_OUTPUT.PUT_LINE('Highest Paid: ' || v_max_name ||
' - RWF ' || TO_CHAR(v_max_sal,'999,999,999'));
DBMS_OUTPUT.PUT_LINE('==========================================');
END;
/

-- TASK E3: FOR Loop, Academic Performance Table
-- Student: CYUSA Salim ID: 29677

SET SERVEROUTPUT ON
DECLARE
v_first students.first_name%TYPE;
v_last students.last_name%TYPE;
v_gpa students.gpa%TYPE;
v_enrolls NUMBER;
v_label VARCHAR2(30);
v_load VARCHAR2(30);
v_printed NUMBER := 0;
v_summa NUMBER := 0;
v_magna NUMBER := 0;
v_cum NUMBER := 0;
v_satis NUMBER := 0;
v_prob NUMBER := 0;
BEGIN
FOR v_id IN 1001..1010 LOOP
SELECT first_name, last_name, gpa
INTO v_first, v_last, v_gpa
FROM students
WHERE student_id = v_id;
SELECT COUNT(*)
INTO v_enrolls
FROM enrollments
WHERE student_id = v_id;
v_label := CASE
WHEN v_gpa >= 3.9 THEN 'Summa Cum Laude'
WHEN v_gpa >= 3.7 THEN 'Magna Cum Laude'
WHEN v_gpa >= 3.5 THEN 'Cum Laude'
WHEN v_gpa >= 3.0 THEN 'Satisfactory'
ELSE 'Probation'
END;
v_load := CASE
WHEN v_enrolls <= 1 THEN 'Under-enrolled'
WHEN v_enrolls <= 3 THEN 'Normal Load'
ELSE 'Full Load'
END;
v_printed := v_printed + 1;
IF v_label = 'Summa Cum Laude' THEN
v_summa := v_summa + 1;
ELSIF v_label = 'Magna Cum Laude' THEN
v_magna := v_magna + 1;
ELSIF v_label = 'Cum Laude' THEN
v_cum := v_cum + 1;
ELSIF v_label = 'Satisfactory' THEN
v_satis := v_satis + 1;
ELSE
v_prob := v_prob + 1;
END IF;
DBMS_OUTPUT.PUT_LINE(
'ID:' || v_id ||
' | ' || v_first || ' ' || v_last ||
' | GPA:' || v_gpa ||
' | ' || v_label ||
' | ' || v_load);
END LOOP;
DBMS_OUTPUT.PUT_LINE(' ');
DBMS_OUTPUT.PUT_LINE('Students Printed: ' || v_printed);
DBMS_OUTPUT.PUT_LINE('Summa Cum Laude: ' || v_summa);
DBMS_OUTPUT.PUT_LINE('Magna Cum Laude: ' || v_magna);
DBMS_OUTPUT.PUT_LINE('Cum Laude: ' || v_cum);
DBMS_OUTPUT.PUT_LINE('Satisfactory: ' || v_satis);
DBMS_OUTPUT.PUT_LINE('Probation: ' || v_prob);
END;
/

-- TASK F1: Employee Profile Report
-- Student: CYUSA Salim ID: 29677
SET SERVEROUTPUT ON;
DECLARE
v_emp employees%ROWTYPE;
v_years NUMBER;
v_status VARCHAR2(20);
v_grade NUMBER;
v_raise VARCHAR2(30);
v_proposed NUMBER;
v_colleagues NUMBER := 0;
v_dept_max NUMBER := 0;
v_earn_more NUMBER := 0;
BEGIN
SELECT *
INTO v_emp
FROM employees
WHERE employee_id = 5;
v_years := ROUND(
MONTHS_BETWEEN(SYSDATE,
v_emp.hire_date) / 12,
1);
IF v_years < 2 THEN
v_status := 'Probationary';
ELSIF v_years <= 5 THEN
v_status := 'Confirmed';
ELSE
v_status := 'Senior Staff';
END IF;
v_grade :=
CASE
WHEN v_emp.salary >= 100000 THEN 5
WHEN v_emp.salary >= 85000 THEN 4
WHEN v_emp.salary >= 70000 THEN 3
WHEN v_emp.salary >= 55000 THEN 2
ELSE 1
END;
IF v_years > 3
AND v_emp.salary < 85000 THEN
v_raise := 'Raise recommended';
v_proposed := v_emp.salary * 1.10;
ELSE
v_raise := 'No raise due';
v_proposed := v_emp.salary;
END IF;
FOR r IN (
SELECT first_name, salary
FROM employees
WHERE department = v_emp.department
)
LOOP
IF r.salary > v_dept_max THEN
v_dept_max := r.salary;
END IF;
IF r.salary > v_emp.salary THEN
v_earn_more := v_earn_more + 1;
END IF;
v_colleagues := v_colleagues + 1;
END LOOP;
v_colleagues := v_colleagues - 1;
DBMS_OUTPUT.PUT_LINE(RPAD('=',40,'='));
DBMS_OUTPUT.PUT_LINE('EMPLOYEE PROFILE REPORT');
DBMS_OUTPUT.PUT_LINE('AUCA Staff Records System');
DBMS_OUTPUT.PUT_LINE(RPAD('=',40,'='));
DBMS_OUTPUT.PUT_LINE(
'Employee: ' ||
v_emp.first_name || ' ' ||
v_emp.last_name ||
' (ID: ' || v_emp.employee_id || ')'
);
DBMS_OUTPUT.PUT_LINE(
'Department: ' || v_emp.department
);
DBMS_OUTPUT.PUT_LINE(
'Job Title: ' || v_emp.job_title
);
DBMS_OUTPUT.PUT_LINE(
'Hire Date: ' ||
TO_CHAR(v_emp.hire_date, 'DD-MON-YY') ||
' | Years of Service: ' ||
v_years
);
DBMS_OUTPUT.PUT_LINE(
'Service Status: ' || v_status
);
DBMS_OUTPUT.PUT_LINE(RPAD('-',40,'-'));
DBMS_OUTPUT.PUT_LINE(
'Salary: RWF ' ||
TO_CHAR(v_emp.salary,'999,999') ||
' | Pay Grade: ' ||
v_grade
);
DBMS_OUTPUT.PUT_LINE(
'Raise Status: ' || v_raise
);
DBMS_OUTPUT.PUT_LINE(
'Proposed Salary: RWF ' ||
TO_CHAR(v_proposed,'999,999')
);
DBMS_OUTPUT.PUT_LINE(RPAD('-',40,'-'));
DBMS_OUTPUT.PUT_LINE(
'Dept. Colleagues: ' || v_colleagues
);
DBMS_OUTPUT.PUT_LINE(
'Dept. Highest Salary: RWF ' ||
TO_CHAR(v_dept_max,'999,999')
);
DBMS_OUTPUT.PUT_LINE(
'Colleagues Earning More: ' ||
v_earn_more
);
DBMS_OUTPUT.PUT_LINE(RPAD('=',40,'='));
END;
/

-- TASK G1: SQL equivalent of the E2 report
-- Student: CYUSA Salim ID: 29677
SELECT
COUNT(*) AS total_employees,
SUM(salary) AS total_salary_bill,
ROUND(AVG(salary), 2) AS average_salary,
COUNT(CASE
WHEN salary > 75000 THEN 1
END) AS high_earners,
COUNT(CASE
WHEN salary < 65000 THEN 1
END) AS low_earners,
MAX(first_name || ' ' || last_name)
KEEP (DENSE_RANK FIRST ORDER BY salary DESC)
AS highest_paid,
MAX(salary) AS highest_salary
FROM employees
WHERE department = 'Computer Science';

