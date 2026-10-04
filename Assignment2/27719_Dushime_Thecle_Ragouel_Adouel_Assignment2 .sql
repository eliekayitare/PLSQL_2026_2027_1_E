
SET SERVEROUTPUT ON

--A1
SELECT d.department_name, d.location,
COUNT(e.employee_id) AS num_employees,
NVL(SUM(e.salary), 0) AS total_salary_bill,
NVL(ROUND(AVG(e.salary), 2), 0) AS avg_salary,
(SELECT COUNT(*) FROM courses c WHERE c.department = d.department_name) AS num_courses
FROM departments d
LEFT JOIN employees e ON e.department = d.department_name
GROUP BY d.department_name, d.location
ORDER BY total_salary_bill DESC;


-- A1(b): Departments over budget

SELECT d.department_name,
       d.budget,
       SUM(e.salary)            AS total_salary_bill,
       SUM(e.salary) - d.budget AS over_budget
FROM   departments d
JOIN   employees e ON e.department = d.department_name
GROUP BY d.department_name, d.budget
HAVING SUM(e.salary) > d.budget;

--  B1: Variables and DBMS_OUTPUT

DECLARE
  v_course  VARCHAR2(100);
  v_credits NUMBER(1) := 4;
  v_start   DATE := DATE '2024-09-01';
  v_heavy   BOOLEAN;
BEGIN
  SELECT course_name INTO v_course FROM courses WHERE course_id = 110; -- any course
  v_heavy := (v_credits >= 3);                 -- boolean expression
  DBMS_OUTPUT.PUT_LINE('Course: ' || v_course);
  DBMS_OUTPUT.PUT_LINE('Credits: ' || v_credits);
  DBMS_OUTPUT.PUT_LINE('Semester Start: ' || TO_CHAR(v_start, 'DD-MON-YY'));
  -- BOOLEAN can't be concatenated: convert with CASE
  DBMS_OUTPUT.PUT_LINE('Heavy Course: ' || CASE WHEN v_heavy THEN 'TRUE' ELSE 'FALSE' END);
END;
/

--B2: SELECT INTO with %TYPE
DECLARE
  v_name   courses.course_name%TYPE;
  v_instr  courses.instructor%TYPE;
  v_cred   courses.credits%TYPE;
  v_max    courses.max_students%TYPE;
BEGIN
  SELECT course_name, instructor, credits, max_students
  INTO   v_name, v_instr, v_cred, v_max
  FROM   courses WHERE course_id = 110;
  DBMS_OUTPUT.PUT_LINE('Course: ' || v_name);
  DBMS_OUTPUT.PUT_LINE('Instructor: ' || v_instr);
  DBMS_OUTPUT.PUT_LINE('Credits: ' || v_cred);
  DBMS_OUTPUT.PUT_LINE('Max Students: ' || v_max);
  IF v_max <= 25 THEN
    DBMS_OUTPUT.PUT_LINE('Limited seats available!');
  END IF;
END;
/

-- B3: %ROWTYPE

DECLARE
  v_emp employees%ROWTYPE;
BEGIN
  SELECT * INTO v_emp FROM employees WHERE employee_id = 22;
  DBMS_OUTPUT.PUT_LINE('Name: ' || v_emp.first_name || ' ' || v_emp.last_name);
  DBMS_OUTPUT.PUT_LINE('Department: ' || v_emp.department);
  DBMS_OUTPUT.PUT_LINE('Salary: RWF ' || TO_CHAR(v_emp.salary, 'FM999,999,999'));
  DBMS_OUTPUT.PUT_LINE('Hire Year: ' || EXTRACT(YEAR FROM v_emp.hire_date));
  -- complete years: MONTHS_BETWEEN / 12, truncated
  DBMS_OUTPUT.PUT_LINE('Complete years worked: '
      || TRUNC(MONTHS_BETWEEN(SYSDATE, v_emp.hire_date) / 12));
END;
/

-- C1: Commission checker
DECLARE
  v_emp employees%ROWTYPE;
BEGIN
  SELECT * INTO v_emp FROM employees WHERE employee_id = 1;
  IF v_emp.commission_pct IS NOT NULL AND v_emp.salary > 80000 THEN
    DBMS_OUTPUT.PUT_LINE('High-value manager with commission');
  ELSIF v_emp.commission_pct IS NOT NULL THEN            -- salary <= 80,000
    DBMS_OUTPUT.PUT_LINE('Manager with commission, standard tier');
  ELSIF v_emp.salary > 90000 THEN                        -- commission IS NULL
    DBMS_OUTPUT.PUT_LINE('Senior employee, consider adding a commission incentive');
  ELSE
    DBMS_OUTPUT.PUT_LINE('Standard employee profile');
  END IF;
  DBMS_OUTPUT.PUT_LINE('Total potential earnings: RWF ' ||
     TO_CHAR(v_emp.salary + (v_emp.salary * NVL(v_emp.commission_pct, 0)), 'FM999,999,999.99'));
END;
/

--  C2: Course availability
DECLARE
  v_name     courses.course_name%TYPE;
  v_max      courses.max_students%TYPE;
  v_enrolled NUMBER;
  v_status   VARCHAR2(60);
BEGIN
  SELECT course_name, max_students INTO v_name, v_max
  FROM courses WHERE course_id = 103;
  SELECT COUNT(*) INTO v_enrolled FROM enrollments WHERE course_id = 103;

  IF v_enrolled >= v_max THEN                 -- test FULL first so ranges don't overlap
    v_status := 'FULL, enrollment closed';
  ELSIF v_enrolled > v_max * 0.8 THEN
    v_status := 'Almost full, enroll soon';
  ELSIF v_enrolled >= v_max * 0.5 THEN
    v_status := 'Filling up, limited seats';
  ELSE
    v_status := 'Open, plenty of seats available';
  END IF;

  DBMS_OUTPUT.PUT_LINE('Course: ' || v_name);
  DBMS_OUTPUT.PUT_LINE('Max Capacity: ' || v_max);
  DBMS_OUTPUT.PUT_LINE('Current Enrollment: ' || v_enrolled);
  DBMS_OUTPUT.PUT_LINE('Status: ' || v_status);
END;
/

--  C3: Student age check

DECLARE
  v_stu students%ROWTYPE;
  v_age NUMBER;
BEGIN
  SELECT * INTO v_stu FROM students WHERE student_id = 1020;
  v_age := TRUNC(MONTHS_BETWEEN(SYSDATE, v_stu.date_of_birth) / 12);
  DBMS_OUTPUT.PUT_LINE(v_stu.first_name || ' ' || v_stu.last_name || ', age ' || v_age);
  IF v_age < 18 THEN
    DBMS_OUTPUT.PUT_LINE('Minor student, parental consent required');
  ELSIF v_age <= 25 THEN
    DBMS_OUTPUT.PUT_LINE('Traditional student age');
  ELSE
    DBMS_OUTPUT.PUT_LINE('Mature student, eligible for the evening program');
  END IF;
  -- separate IF for the cohort note
  IF EXTRACT(YEAR FROM v_stu.enrollment_date) = 2023 THEN
    DBMS_OUTPUT.PUT_LINE('First-year cohort (2023)');
  ELSE
    DBMS_OUTPUT.PUT_LINE('Joined in ' || EXTRACT(YEAR FROM v_stu.enrollment_date));
  END IF;
END;
/

--  D1: Score to grade (searched CASE)
DECLARE
  v_score    enrollments.score%TYPE;
  v_stored   enrollments.grade%TYPE;
  v_computed VARCHAR2(20);
BEGIN
  SELECT score, grade INTO v_score, v_stored FROM enrollments WHERE enrollment_id = 5;
  v_computed := CASE
                  WHEN v_score IS NULL THEN 'Not yet graded'  -- NULL check first
                  WHEN v_score >= 90 THEN 'A'
                  WHEN v_score >= 80 THEN 'B'
                  WHEN v_score >= 70 THEN 'C'
                  WHEN v_score >= 60 THEN 'D'
                  ELSE 'F'
                END;
  DBMS_OUTPUT.PUT_LINE('Score: ' || NVL(TO_CHAR(v_score), 'NULL'));
  IF v_computed = v_stored THEN
    DBMS_OUTPUT.PUT_LINE('Grade match: YES');
  ELSE
    DBMS_OUTPUT.PUT_LINE('Grade match: NO (stored ' || v_stored || ', computed ' || v_computed || ')');
  END IF;
END;
/

-- D2: Building code (simple CASE) + budget status (CASE expression)
DECLARE
  v_dept departments%ROWTYPE;
  v_code VARCHAR2(40);
BEGIN
  SELECT * INTO v_dept FROM departments WHERE department_name = 'Computer Science';
  v_code := CASE v_dept.department_name
              WHEN 'Computer Science' THEN 'BLD-CS | ICT Wing'
              WHEN 'Mathematics'      THEN 'BLD-MT | Science Wing'
              WHEN 'Business'         THEN 'BLD-BS | Commerce Wing'
              WHEN 'Engineering'      THEN 'BLD-EN | Technical Wing'
              WHEN 'Psychology'       THEN 'BLD-PS | Humanities Wing'
              ELSE 'BLD-GN | General Wing'
            END;
  DBMS_OUTPUT.PUT_LINE('Department: ' || v_dept.department_name);
  DBMS_OUTPUT.PUT_LINE('Building: ' || v_code);
  DBMS_OUTPUT.PUT_LINE('Budget status: ' ||
     CASE WHEN v_dept.budget > 600000 THEN 'Well Funded'
          WHEN v_dept.budget >= 400000 THEN 'Adequately Funded'
          ELSE 'Underfunded' END);
END;
/

--  D3: Job title rank
DECLARE
  v_emp   employees%ROWTYPE;
  v_rank  NUMBER;
  v_title VARCHAR2(30);
BEGIN
  SELECT * INTO v_emp FROM employees WHERE employee_id = 14;
  CASE
    WHEN v_emp.job_title = 'Full Professor'      THEN v_rank := 1; v_title := 'Senior Academic';
    WHEN v_emp.job_title = 'Associate Professor' THEN v_rank := 2; v_title := 'Mid Academic';
    WHEN v_emp.job_title = 'Assistant Professor' THEN v_rank := 3; v_title := 'Junior Academic';
    WHEN v_emp.job_title LIKE '%Developer%' OR v_emp.job_title LIKE '%Engineer%'
                                                  THEN v_rank := 4; v_title := 'Technical Staff';
    WHEN v_emp.job_title LIKE '%Admin%' OR v_emp.job_title LIKE '%Coordinator%'
                                                  THEN v_rank := 5; v_title := 'Administrative Staff';
    ELSE v_rank := 6; v_title := 'General Staff';
  END CASE;
  DBMS_OUTPUT.PUT_LINE('Employee: ' || v_emp.first_name || ' ' || v_emp.last_name);
  DBMS_OUTPUT.PUT_LINE('Job Title: ' || v_emp.job_title);
  DBMS_OUTPUT.PUT_LINE('Rank: ' || v_rank || ' - ' || v_title);
  DBMS_OUTPUT.PUT_LINE('Salary: RWF ' || TO_CHAR(v_emp.salary, 'FM999,999,999'));
  IF v_rank <= 2 AND v_emp.salary < 100000 THEN
    DBMS_OUTPUT.PUT_LINE('Promotion eligible');
  ELSE
    DBMS_OUTPUT.PUT_LINE('Not eligible for promotion yet');
  END IF;
END;
/

-- E1: Basic LOOP - tuition calculator
DECLARE
  c_rate      CONSTANT NUMBER := 150000;
  v_id        courses.course_id%TYPE := 101;
  v_max_id    courses.course_id%TYPE;
  v_name      courses.course_name%TYPE;
  v_cred      courses.credits%TYPE;
  v_total_cr  NUMBER := 0;
BEGIN
  SELECT MAX(course_id) INTO v_max_id FROM courses;   -- safety stop, not hardcoded
  LOOP
    SELECT course_name, credits INTO v_name, v_cred FROM courses WHERE course_id = v_id;
    v_total_cr := v_total_cr + v_cred;
    DBMS_OUTPUT.PUT_LINE('Added: ' || v_name || ' (' || v_cred || ') | Total: '
        || v_total_cr || ' credits | RWF ' || TO_CHAR(v_total_cr * c_rate, 'FM999,999,999'));
    v_id := v_id + 1;
    EXIT WHEN v_total_cr >= 15 OR v_id > v_max_id;
  END LOOP;
  DBMS_OUTPUT.PUT_LINE('Final total: ' || v_total_cr || ' credits, RWF '
      || TO_CHAR(v_total_cr * c_rate, 'FM999,999,999'));
  DBMS_OUTPUT.PUT_LINE('Average cost per credit: RWF '
      || TO_CHAR((v_total_cr * c_rate) / v_total_cr, 'FM999,999,999'));
END;
/

--  E2: WHILE loop with explicit cursor
DECLARE
  CURSOR c_cs IS
    SELECT first_name, last_name, salary FROM employees
    WHERE department = 'Computer Science';
  v_row     c_cs%ROWTYPE;
  v_count   NUMBER := 0;
  v_total   NUMBER := 0;
  v_high    NUMBER := 0;
  v_low     NUMBER := 0;
  v_top_sal NUMBER := -1;
  v_top_nm  VARCHAR2(100);
BEGIN
  OPEN c_cs;
  FETCH c_cs INTO v_row;                 
  WHILE c_cs%FOUND LOOP
    v_count := v_count + 1;
    v_total := v_total + v_row.salary;
    IF v_row.salary > 75000 THEN v_high := v_high + 1; END IF;
    IF v_row.salary < 65000 THEN v_low  := v_low  + 1; END IF;
    IF v_row.salary > v_top_sal THEN
      v_top_sal := v_row.salary;
      v_top_nm  := v_row.first_name || ' ' || v_row.last_name;
    END IF;
    FETCH c_cs INTO v_row;               
  END LOOP;
  CLOSE c_cs;
  DBMS_OUTPUT.PUT_LINE('Computer Science Salary Report');
  DBMS_OUTPUT.PUT_LINE('Total Employees: ' || v_count);
  DBMS_OUTPUT.PUT_LINE('Total Salary Bill: RWF ' || TO_CHAR(v_total, 'FM999,999,999'));
  DBMS_OUTPUT.PUT_LINE('Average Salary: RWF ' || TO_CHAR(ROUND(v_total / v_count, 2), 'FM999,999,999.00'));
  DBMS_OUTPUT.PUT_LINE('High Earners (>75k): ' || v_high);
  DBMS_OUTPUT.PUT_LINE('Low Earners (<65k): ' || v_low);
  DBMS_OUTPUT.PUT_LINE('Highest Paid: ' || v_top_nm || ' - RWF ' || TO_CHAR(v_top_sal, 'FM999,999,999'));
  
END;
/

--  E3: Numeric FOR loop
DECLARE
  v_name   VARCHAR2(100);
  v_gpa    students.gpa%TYPE;
  v_enr    NUMBER;
  v_perf   VARCHAR2(20);
  v_load   VARCHAR2(20);
  v_printed NUMBER := 0;
  v_summa NUMBER := 0; v_magna NUMBER := 0; v_cum NUMBER := 0;
  v_sat   NUMBER := 0; v_prob  NUMBER := 0;
BEGIN
  FOR i IN 1001 .. 1010 LOOP
    SELECT first_name || ' ' || last_name, gpa INTO v_name, v_gpa
    FROM students WHERE student_id = i;
    SELECT COUNT(*) INTO v_enr FROM enrollments WHERE student_id = i;

    v_perf := CASE WHEN v_gpa >= 3.9 THEN 'Summa Cum Laude'
                   WHEN v_gpa >= 3.7 THEN 'Magna Cum Laude'
                   WHEN v_gpa >= 3.5 THEN 'Cum Laude'
                   WHEN v_gpa >= 3.0 THEN 'Satisfactory'
                   ELSE 'Probation' END;
    v_load := CASE WHEN v_enr <= 1 THEN 'Under-enrolled'
                   WHEN v_enr <= 3 THEN 'Normal Load'
                   ELSE 'Full Load' END;

    CASE v_perf                              -- tally per label
      WHEN 'Summa Cum Laude' THEN v_summa := v_summa + 1;
      WHEN 'Magna Cum Laude' THEN v_magna := v_magna + 1;
      WHEN 'Cum Laude'       THEN v_cum   := v_cum + 1;
      WHEN 'Satisfactory'    THEN v_sat   := v_sat + 1;
      ELSE v_prob := v_prob + 1;
    END CASE;
    v_printed := v_printed + 1;
    DBMS_OUTPUT.PUT_LINE('ID:' || i || ' | ' || v_name || ' | GPA:' || v_gpa
        || ' | ' || v_perf || ' | ' || v_load);
  END LOOP;
  DBMS_OUTPUT.PUT_LINE('Students printed: ' || v_printed);
  DBMS_OUTPUT.PUT_LINE('Summa: ' || v_summa || ' | Magna: ' || v_magna || ' | Cum Laude: ' || v_cum
      || ' | Satisfactory: ' || v_sat || ' | Probation: ' || v_prob);
END;
/

-- F1: Employee profile report
DECLARE
  v_emp      employees%ROWTYPE;
  v_years    NUMBER;
  v_status   VARCHAR2(20);
  v_grade    NUMBER;
  v_raise    VARCHAR2(20);
  v_proposed NUMBER;
  v_colleagues NUMBER := 0;
  v_max_sal    NUMBER := 0;
  v_earn_more  NUMBER := 0;
BEGIN
  -- Step 1: profile
  SELECT * INTO v_emp FROM employees WHERE employee_id = 5;
  v_years := MONTHS_BETWEEN(SYSDATE, v_emp.hire_date) / 12;
  IF v_years < 2 THEN v_status := 'Probationary';
  ELSIF v_years <= 5 THEN v_status := 'Confirmed';
  ELSE v_status := 'Senior Staff';
  END IF;


  v_grade := CASE WHEN v_emp.salary < 50000 THEN 1
                  WHEN v_emp.salary < 65000 THEN 2
                  WHEN v_emp.salary < 80000 THEN 3
                  WHEN v_emp.salary < 95000 THEN 4
                  ELSE 5 END;
  IF v_years > 3 AND v_emp.salary < 85000 THEN
    v_raise := 'Raise recommended';
    v_proposed := v_emp.salary * 1.10;
  ELSE
    v_raise := 'No raise due';
    v_proposed := NULL;
  END IF;

  -- Step 3: 
  FOR r IN (SELECT employee_id, salary FROM employees
            WHERE department = v_emp.department) LOOP
    IF r.salary > v_max_sal THEN v_max_sal := r.salary; END IF;
    IF r.employee_id <> v_emp.employee_id THEN
      v_colleagues := v_colleagues + 1;
      IF r.salary > v_emp.salary THEN v_earn_more := v_earn_more + 1; END IF;
    END IF;
  END LOOP;

  -- Step 4: report
  DBMS_OUTPUT.PUT_LINE('========================================');
  DBMS_OUTPUT.PUT_LINE(' EMPLOYEE PROFILE REPORT');
  DBMS_OUTPUT.PUT_LINE(' AUCA Staff Records System');
  DBMS_OUTPUT.PUT_LINE('========================================');
  DBMS_OUTPUT.PUT_LINE('Employee: ' || v_emp.first_name || ' ' || v_emp.last_name
      || ' (ID: ' || v_emp.employee_id || ')');
  DBMS_OUTPUT.PUT_LINE('Department: ' || v_emp.department);
  DBMS_OUTPUT.PUT_LINE('Job Title: ' || v_emp.job_title);
  DBMS_OUTPUT.PUT_LINE('Hire Date: ' || TO_CHAR(v_emp.hire_date, 'DD-MON-YY')
      || ' | Years of Service: ' || TO_CHAR(v_years, 'FM990.0'));
  DBMS_OUTPUT.PUT_LINE('Service Status: ' || v_status);
  DBMS_OUTPUT.PUT_LINE('----------------------------------------');
  DBMS_OUTPUT.PUT_LINE('Salary: RWF ' || TO_CHAR(v_emp.salary, 'FM999,999')
      || ' | Pay Grade: ' || v_grade);
  DBMS_OUTPUT.PUT_LINE('Raise Status: ' || v_raise);
  DBMS_OUTPUT.PUT_LINE('Proposed Salary: RWF ' ||
      CASE WHEN v_proposed IS NULL THEN 'N/A' ELSE TO_CHAR(v_proposed, 'FM999,999') END);
  DBMS_OUTPUT.PUT_LINE('----------------------------------------');
  DBMS_OUTPUT.PUT_LINE('Dept. Colleagues: ' || v_colleagues);
  DBMS_OUTPUT.PUT_LINE('Dept. Highest Salary: RWF ' || TO_CHAR(v_max_sal, 'FM999,999'));
  DBMS_OUTPUT.PUT_LINE('Colleagues Earning More: ' || v_earn_more);
  DBMS_OUTPUT.PUT_LINE('========================================');
END;
/
--
-- TASK G1: Plain-SQL equivalent of the E2 report
SELECT COUNT(*)                                            AS total_employees,
       SUM(salary)                                         AS total_salary_bill,
       ROUND(AVG(salary), 2)                               AS avg_salary,
       COUNT(CASE WHEN salary > 75000 THEN 1 END)          AS high_earners,
       COUNT(CASE WHEN salary < 65000 THEN 1 END)          AS low_earners,
       MAX(first_name || ' ' || last_name)
         KEEP (DENSE_RANK FIRST ORDER BY salary DESC)      AS highest_paid,
       MAX(salary)                                         AS highest_salary
FROM   employees
WHERE  department = 'Computer Science';
