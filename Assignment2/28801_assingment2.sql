SET SERVEROUTPUT ON;

-- ============================================
-- TASK A1(a): Department summary
-- Student: Obay Eljinaid Benoof Abbas | ID: 28801
-- ============================================
-- LEFT JOIN keeps departments with no employees (they show 0).
-- Correlated subquery counts courses separately to avoid row multiplication.
SELECT d.department_name,
       d.location,
       COUNT(e.employee_id)               AS num_employees,
       NVL(SUM(e.salary), 0)              AS total_salary_bill,
       NVL(ROUND(AVG(e.salary), 2), 0)    AS avg_salary,
       (SELECT COUNT(*) FROM courses c
         WHERE c.department = d.department_name) AS num_courses
FROM departments d
LEFT JOIN employees e ON e.department = d.department_name
GROUP BY d.department_name, d.location
ORDER BY total_salary_bill DESC;














-- ============================================
-- TASK A1(b): Departments over budget
-- Student: Obay Eljinaid Benoof Abbas | ID: 28801
-- ============================================
-- GROUP BY + HAVING keeps only departments whose salary bill exceeds budget.
SELECT d.department_name,
       d.budget,
       SUM(e.salary)            AS total_salary_bill,
       SUM(e.salary) - d.budget AS over_budget
FROM departments d
JOIN employees e ON e.department = d.department_name
GROUP BY d.department_name, d.budget
HAVING SUM(e.salary) > d.budget;


















-- ============================================
-- TASK B1: Variables and DBMS_OUTPUT
-- Student: Obay Eljinaid Benoof Abbas | ID: 28801
-- ============================================
DECLARE
  v_course_name    VARCHAR2(100);
  v_credits        NUMBER(1);
  v_semester_start DATE := DATE '2024-09-01';
  v_heavy          BOOLEAN;
BEGIN
  SELECT course_name INTO v_course_name
  FROM courses WHERE course_id = 101;      -- any course from COURSES
  v_credits := 4;
  v_heavy   := (v_credits >= 3);           -- TRUE if 3 or more credits
  DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_name);
  DBMS_OUTPUT.PUT_LINE('Credits: ' || v_credits);
  DBMS_OUTPUT.PUT_LINE('Semester Start: ' || UPPER(TO_CHAR(v_semester_start, 'DD-MON-YY')));
  -- BOOLEAN cannot be printed directly, so convert it with CASE
  DBMS_OUTPUT.PUT_LINE('Heavy Course: ' || CASE WHEN v_heavy THEN 'TRUE' ELSE 'FALSE' END);
END;
/














-- ============================================
-- TASK B2: SELECT INTO with %TYPE
-- Student: Obay Eljinaid Benoof Abbas | ID: 28801
-- ============================================
-- Variables use %TYPE so they always match the column data types.
DECLARE
  v_name    courses.course_name%TYPE;
  v_instr   courses.instructor%TYPE;
  v_credits courses.credits%TYPE;
  v_max     courses.max_students%TYPE;
BEGIN
  SELECT course_name, instructor, credits, max_students
    INTO v_name, v_instr, v_credits, v_max
  FROM courses WHERE course_id = 110;
  DBMS_OUTPUT.PUT_LINE('Course: ' || v_name);
  DBMS_OUTPUT.PUT_LINE('Instructor: ' || v_instr);
  DBMS_OUTPUT.PUT_LINE('Credits: ' || v_credits);
  DBMS_OUTPUT.PUT_LINE('Max Students: ' || v_max);
  -- Warn when the course has 25 or fewer seats
  IF v_max <= 25 THEN
    DBMS_OUTPUT.PUT_LINE('Limited seats available!');
  END IF;
END;
/














-- ============================================
-- TASK B3: %ROWTYPE
-- Student: Obay Eljinaid Benoof Abbas | ID: 28801
-- ============================================
-- v_emp holds a full row of EMPLOYEES, so each field is v_emp.column_name.
DECLARE
  v_emp   employees%ROWTYPE;
  v_years NUMBER;
BEGIN
  SELECT * INTO v_emp FROM employees WHERE employee_id = 22;
  -- Complete years of service = months between hire date and today / 12, truncated
  v_years := TRUNC(MONTHS_BETWEEN(SYSDATE, v_emp.hire_date) / 12);
  DBMS_OUTPUT.PUT_LINE('Name: ' || v_emp.first_name || ' ' || v_emp.last_name);
  DBMS_OUTPUT.PUT_LINE('Department: ' || v_emp.department);
  DBMS_OUTPUT.PUT_LINE('Salary: ' || v_emp.salary);
  DBMS_OUTPUT.PUT_LINE('Hire Year: ' || EXTRACT(YEAR FROM v_emp.hire_date));
  DBMS_OUTPUT.PUT_LINE('Years worked: ' || v_years);
END;
/














-- ============================================
-- TASK C1: Employee Commission Checker
-- Student: Obay Eljinaid Benoof Abbas | ID: 28801
-- ============================================
-- IF/ELSIF/ELSE checks commission_pct and salary; exactly one message is printed.
DECLARE
  v_emp employees%ROWTYPE;
BEGIN
  SELECT * INTO v_emp FROM employees WHERE employee_id = 1;
  IF v_emp.commission_pct IS NOT NULL AND v_emp.salary > 80000 THEN
    DBMS_OUTPUT.PUT_LINE('High-value manager with commission');
  ELSIF v_emp.commission_pct IS NOT NULL AND v_emp.salary <= 80000 THEN
    DBMS_OUTPUT.PUT_LINE('Manager with commission, standard tier');
  ELSIF v_emp.commission_pct IS NULL AND v_emp.salary > 90000 THEN
    DBMS_OUTPUT.PUT_LINE('Senior employee, consider adding a commission incentive');
  ELSE
    DBMS_OUTPUT.PUT_LINE('Standard employee profile');
  END IF;
  -- NVL treats a NULL commission as 0 so the calculation never returns NULL
  DBMS_OUTPUT.PUT_LINE('Total potential earnings: ' ||
     (v_emp.salary + (v_emp.salary * NVL(v_emp.commission_pct, 0))));
END;
/















-- ============================================
-- TASK C2: Course Availability Check
-- Student: Obay Eljinaid Benoof Abbas | ID: 28801
-- ============================================
-- Count enrollments with SELECT COUNT(*), then compare with max_students using IF/ELSIF.
DECLARE
  v_course   courses%ROWTYPE;
  v_enrolled NUMBER;
  v_status   VARCHAR2(50);
BEGIN
  SELECT * INTO v_course FROM courses WHERE course_id = 103;
  SELECT COUNT(*) INTO v_enrolled FROM enrollments WHERE course_id = 103;
  IF v_enrolled < v_course.max_students * 0.5 THEN
    v_status := 'Open, plenty of seats available';
  ELSIF v_enrolled <= v_course.max_students * 0.8 THEN
    v_status := 'Filling up, limited seats';
  ELSIF v_enrolled < v_course.max_students THEN
    v_status := 'Almost full, enroll soon';
  ELSE
    v_status := 'FULL, enrollment closed';
  END IF;
  DBMS_OUTPUT.PUT_LINE('Course: ' || v_course.course_name);
  DBMS_OUTPUT.PUT_LINE('Maximum capacity: ' || v_course.max_students);
  DBMS_OUTPUT.PUT_LINE('Current enrollment: ' || v_enrolled);
  DBMS_OUTPUT.PUT_LINE('Availability: ' || v_status);
END;
/














-- ============================================
-- TASK C3: Student Age Check
-- Student: Obay Eljinaid Benoof Abbas | ID: 28801
-- ============================================
-- Age in whole years = TRUNC(MONTHS_BETWEEN(SYSDATE, date_of_birth) / 12).
DECLARE
  v_stu students%ROWTYPE;
  v_age NUMBER;
BEGIN
  SELECT * INTO v_stu FROM students WHERE student_id = 1020;
  v_age := TRUNC(MONTHS_BETWEEN(SYSDATE, v_stu.date_of_birth) / 12);
  DBMS_OUTPUT.PUT_LINE('Student: ' || v_stu.first_name || ' ' || v_stu.last_name || ' | Age: ' || v_age);
  -- First IF: age category
  IF v_age < 18 THEN
    DBMS_OUTPUT.PUT_LINE('Minor student, parental consent required');
  ELSIF v_age <= 25 THEN
    DBMS_OUTPUT.PUT_LINE('Traditional student age');
  ELSE
    DBMS_OUTPUT.PUT_LINE('Mature student, eligible for the evening program');
  END IF;
  -- Separate IF: cohort note based on enrollment year
  IF EXTRACT(YEAR FROM v_stu.enrollment_date) = 2023 THEN
    DBMS_OUTPUT.PUT_LINE('First-year cohort (2023)');
  ELSE
    DBMS_OUTPUT.PUT_LINE('Joined in ' || EXTRACT(YEAR FROM v_stu.enrollment_date));
  END IF;
END;
/














 -- ============================================
-- TASK D2: Department Building Codes
-- Student: Obay Eljinaid Benoof Abbas | ID: 28801
-- ============================================
-- Simple CASE maps department_name to a building code;
-- a CASE expression inside PUT_LINE prints the budget status.
DECLARE
  v_dept departments%ROWTYPE;
  v_code VARCHAR2(50);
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
  DBMS_OUTPUT.PUT_LINE('Building code: ' || v_code);
  DBMS_OUTPUT.PUT_LINE('Budget: ' || v_dept.budget);
  DBMS_OUTPUT.PUT_LINE('Budget status: ' ||
     CASE WHEN v_dept.budget > 600000   THEN 'Well Funded'
          WHEN v_dept.budget >= 400000  THEN 'Adequately Funded'
          ELSE 'Underfunded' END);
END;
/














-- ============================================
-- TASK D3: Job Title Rank
-- Student: Obay Eljinaid Benoof Abbas | ID: 28801
-- ============================================
-- Searched CASE assigns a rank number and a rank title from job_title (LIKE for partial matches).
DECLARE
  v_emp   employees%ROWTYPE;
  v_rank  NUMBER;
  v_title VARCHAR2(30);
BEGIN
  SELECT * INTO v_emp FROM employees WHERE employee_id = 14;
  v_rank := CASE
              WHEN v_emp.job_title = 'Full Professor'      THEN 1
              WHEN v_emp.job_title = 'Associate Professor' THEN 2
              WHEN v_emp.job_title = 'Assistant Professor' THEN 3
              WHEN v_emp.job_title LIKE '%Developer%' OR v_emp.job_title LIKE '%Engineer%' THEN 4
              WHEN v_emp.job_title LIKE '%Admin%' OR v_emp.job_title LIKE '%Coordinator%'  THEN 5
              ELSE 6
            END;
  v_title := CASE
               WHEN v_rank = 1 THEN 'Senior Academic'
               WHEN v_rank = 2 THEN 'Mid Academic'
               WHEN v_rank = 3 THEN 'Junior Academic'
               WHEN v_rank = 4 THEN 'Technical Staff'
               WHEN v_rank = 5 THEN 'Administrative Staff'
               ELSE 'General Staff'
             END;
  DBMS_OUTPUT.PUT_LINE('Employee: ' || v_emp.first_name || ' ' || v_emp.last_name);
  DBMS_OUTPUT.PUT_LINE('Job title: ' || v_emp.job_title);
  DBMS_OUTPUT.PUT_LINE('Rank: ' || v_rank || ' - ' || v_title);
  DBMS_OUTPUT.PUT_LINE('Salary: ' || v_emp.salary);
  -- Promotion rule: rank 2 or better (1 or 2) and salary below 100,000
  IF v_rank <= 2 AND v_emp.salary < 100000 THEN
    DBMS_OUTPUT.PUT_LINE('Promotion eligible');
  ELSE
    DBMS_OUTPUT.PUT_LINE('Not eligible for promotion yet');
  END IF;
END;
/














-- ============================================
-- TASK E1: Tuition Fee Calculator (basic LOOP)
-- Student: Obay Eljinaid Benoof Abbas | ID: 28801
-- ============================================
-- Basic LOOP adds courses one at a time starting from course_id 101
-- and exits when the running total reaches 15 credits or more.
DECLARE
  c_fee           CONSTANT NUMBER := 150000;   -- tuition per credit (RWF)
  v_id            courses.course_id%TYPE := 101;
  v_name          courses.course_name%TYPE;
  v_credits       courses.credits%TYPE;
  v_total_credits NUMBER := 0;
  v_total_fee     NUMBER := 0;
BEGIN
  LOOP
    SELECT course_name, credits INTO v_name, v_credits
    FROM courses WHERE course_id = v_id;
    v_total_credits := v_total_credits + v_credits;
    v_total_fee     := v_total_credits * c_fee;
    DBMS_OUTPUT.PUT_LINE('Added: ' || v_name || ' (' || v_credits || ') | Total: ' ||
        v_total_credits || ' credits | RWF ' || TO_CHAR(v_total_fee, 'FM999,999,999'));
    EXIT WHEN v_total_credits >= 15;   -- stop once 15 credits are reached
    v_id := v_id + 1;                  -- move to the next course_id
  END LOOP;
  DBMS_OUTPUT.PUT_LINE('Final total: ' || v_total_credits || ' credits | RWF ' ||
        TO_CHAR(v_total_fee, 'FM999,999,999'));
  DBMS_OUTPUT.PUT_LINE('Average cost per credit: RWF ' ||
        TO_CHAR(v_total_fee / v_total_credits, 'FM999,999,999'));
END;
/















-- ============================================
-- TASK E2: Department Salary Report (WHILE loop)
-- Student: Obay Eljinaid Benoof Abbas | ID: 28801
-- ============================================
-- An explicit cursor loads the Computer Science employees;
-- a WHILE loop processes them while rows are found.
DECLARE
  CURSOR c_emp IS
    SELECT first_name, last_name, salary
    FROM employees
    WHERE department = 'Computer Science';
  v_rec      c_emp%ROWTYPE;
  v_count    NUMBER := 0;
  v_total    NUMBER := 0;
  v_high     NUMBER := 0;
  v_low      NUMBER := 0;
  v_max_sal  NUMBER := 0;
  v_max_name VARCHAR2(100);
BEGIN
  OPEN c_emp;
  FETCH c_emp INTO v_rec;
  WHILE c_emp%FOUND LOOP
    v_count := v_count + 1;
    v_total := v_total + v_rec.salary;
    IF v_rec.salary > 75000 THEN v_high := v_high + 1; END IF;   -- high earners
    IF v_rec.salary < 65000 THEN v_low  := v_low  + 1; END IF;   -- low earners
    -- track the highest-paid employee
    IF v_rec.salary > v_max_sal THEN
      v_max_sal  := v_rec.salary;
      v_max_name := v_rec.first_name || ' ' || v_rec.last_name;
    END IF;
    FETCH c_emp INTO v_rec;   -- fetch the next row
  END LOOP;
  CLOSE c_emp;

  DBMS_OUTPUT.PUT_LINE('===== Computer Science Salary Report =====');
  DBMS_OUTPUT.PUT_LINE('Total Employees: ' || v_count);
  DBMS_OUTPUT.PUT_LINE('Total Salary Bill: RWF ' || TO_CHAR(v_total, 'FM999,999,999'));
  DBMS_OUTPUT.PUT_LINE('Average Salary: RWF ' || TO_CHAR(ROUND(v_total / v_count, 2), 'FM999,999,999.00'));
  DBMS_OUTPUT.PUT_LINE('High Earners (>75k): ' || v_high);
  DBMS_OUTPUT.PUT_LINE('Low Earners (<65k): ' || v_low);
  DBMS_OUTPUT.PUT_LINE('Highest Paid: ' || v_max_name || ' - RWF ' || TO_CHAR(v_max_sal, 'FM999,999,999'));
  DBMS_OUTPUT.PUT_LINE('==========================================');
END;
/














-- ============================================
-- TASK E3: Academic Performance Table (FOR loop)
-- Student: Obay Eljinaid Benoof Abbas | ID: 28801
-- ============================================
-- Numeric FOR loop over student IDs 1001 to 1010.
-- Two CASE expressions give the performance label and the course load.
DECLARE
  v_name    VARCHAR2(100);
  v_gpa     students.gpa%TYPE;
  v_enr     NUMBER;
  v_perf    VARCHAR2(20);
  v_load    VARCHAR2(20);
  v_printed NUMBER := 0;
  v_summa   NUMBER := 0;
  v_magna   NUMBER := 0;
  v_cum     NUMBER := 0;
  v_sat     NUMBER := 0;
  v_prob    NUMBER := 0;
BEGIN
  FOR i IN 1001..1010 LOOP
    SELECT first_name || ' ' || last_name, gpa
      INTO v_name, v_gpa
    FROM students WHERE student_id = i;
    -- count the student's enrollments
    SELECT COUNT(*) INTO v_enr FROM enrollments WHERE student_id = i;

    v_perf := CASE WHEN v_gpa >= 3.9 THEN 'Summa Cum Laude'
                   WHEN v_gpa >= 3.7 THEN 'Magna Cum Laude'
                   WHEN v_gpa >= 3.5 THEN 'Cum Laude'
                   WHEN v_gpa >= 3.0 THEN 'Satisfactory'
                   ELSE 'Probation' END;
    v_load := CASE WHEN v_enr <= 1 THEN 'Under-enrolled'
                   WHEN v_enr <= 3 THEN 'Normal Load'
                   ELSE 'Full Load' END;

    -- count students per performance label
    CASE v_perf
      WHEN 'Summa Cum Laude' THEN v_summa := v_summa + 1;
      WHEN 'Magna Cum Laude' THEN v_magna := v_magna + 1;
      WHEN 'Cum Laude'       THEN v_cum   := v_cum   + 1;
      WHEN 'Satisfactory'    THEN v_sat   := v_sat   + 1;
      ELSE v_prob := v_prob + 1;
    END CASE;
    v_printed := v_printed + 1;

    DBMS_OUTPUT.PUT_LINE('ID:' || i || ' | ' || RPAD(v_name, 16) || ' | GPA:' ||
        TO_CHAR(v_gpa, 'FM0.00') || ' | ' || RPAD(v_perf, 16) || ' | ' || v_load);
  END LOOP;

  DBMS_OUTPUT.PUT_LINE('Students printed: ' || v_printed);
  DBMS_OUTPUT.PUT_LINE('Summa Cum Laude: ' || v_summa || ' | Magna Cum Laude: ' || v_magna ||
      ' | Cum Laude: ' || v_cum || ' | Satisfactory: ' || v_sat || ' | Probation: ' || v_prob);
END;
/















-- ============================================
-- TASK F1: Employee Profile Report (Tom Engineer, ID 5)
-- Student: Obay Eljinaid Benoof Abbas | ID: 28801
-- ============================================
-- Pay grade salary ranges (my design):
--   Grade 1: below 40,000      Grade 2: 40,000 - 59,999
--   Grade 3: 60,000 - 79,999   Grade 4: 80,000 - 99,999
--   Grade 5: 100,000 and above
DECLARE
  v_emp        employees%ROWTYPE;
  v_years      NUMBER;
  v_service    VARCHAR2(20);
  v_grade      NUMBER;
  v_raise      VARCHAR2(30);
  v_proposed   NUMBER;
  v_colleagues NUMBER := 0;
  v_max_sal    NUMBER := 0;
  v_more       NUMBER := 0;
BEGIN
  -- Step 1: Profile (%ROWTYPE, years of service, IF/ELSIF/ELSE)
  SELECT * INTO v_emp FROM employees WHERE employee_id = 5;
  v_years := MONTHS_BETWEEN(SYSDATE, v_emp.hire_date) / 12;
  IF v_years < 2 THEN
    v_service := 'Probationary';
  ELSIF v_years <= 5 THEN
    v_service := 'Confirmed';
  ELSE
    v_service := 'Senior Staff';
  END IF;

  -- Step 2: Salary analysis (CASE pay grade + raise decision)
  v_grade := CASE WHEN v_emp.salary < 40000  THEN 1
                  WHEN v_emp.salary < 60000  THEN 2
                  WHEN v_emp.salary < 80000  THEN 3
                  WHEN v_emp.salary < 100000 THEN 4
                  ELSE 5 END;
  IF v_years > 3 AND v_emp.salary < 85000 THEN
    v_raise    := 'Raise recommended';
    v_proposed := v_emp.salary * 1.10;
  ELSE
    v_raise    := 'No raise due';
    v_proposed := v_emp.salary;     -- salary stays the same
  END IF;

  -- Step 3: Department summary (FOR loop over the whole department)
  FOR r IN (SELECT employee_id, salary FROM employees
            WHERE department = v_emp.department) LOOP
    IF r.employee_id <> v_emp.employee_id THEN
      v_colleagues := v_colleagues + 1;               -- colleagues excluding Tom
    END IF;
    IF r.salary > v_max_sal THEN
      v_max_sal := r.salary;                          -- highest salary in the department
    END IF;
    IF r.salary > v_emp.salary THEN
      v_more := v_more + 1;                           -- colleagues earning more than Tom
    END IF;
  END LOOP;

  -- Step 4: Report
  DBMS_OUTPUT.PUT_LINE('=========================================');
  DBMS_OUTPUT.PUT_LINE('   EMPLOYEE PROFILE REPORT');
  DBMS_OUTPUT.PUT_LINE('   AUCA Staff Records System');
  DBMS_OUTPUT.PUT_LINE('=========================================');
  DBMS_OUTPUT.PUT_LINE('Employee: ' || v_emp.first_name || ' ' || v_emp.last_name ||
                       ' (ID: ' || v_emp.employee_id || ')');
  DBMS_OUTPUT.PUT_LINE('Department: ' || v_emp.department);
  DBMS_OUTPUT.PUT_LINE('Job Title: ' || v_emp.job_title);
  DBMS_OUTPUT.PUT_LINE('Hire Date: ' || UPPER(TO_CHAR(v_emp.hire_date, 'DD-MON-YY')) ||
                       ' | Years of Service: ' || TO_CHAR(v_years, 'FM990.0'));
  DBMS_OUTPUT.PUT_LINE('Service Status: ' || v_service);
  DBMS_OUTPUT.PUT_LINE('-----------------------------------------');
  DBMS_OUTPUT.PUT_LINE('Salary: RWF ' || TO_CHAR(v_emp.salary, 'FM999,999') ||
                       ' | Pay Grade: ' || v_grade);
  DBMS_OUTPUT.PUT_LINE('Raise Status: ' || v_raise);
  DBMS_OUTPUT.PUT_LINE('Proposed Salary: RWF ' || TO_CHAR(v_proposed, 'FM999,999'));
  DBMS_OUTPUT.PUT_LINE('-----------------------------------------');
  DBMS_OUTPUT.PUT_LINE('Dept. Colleagues: ' || v_colleagues);
  DBMS_OUTPUT.PUT_LINE('Dept. Highest Salary: RWF ' || TO_CHAR(v_max_sal, 'FM999,999'));
  DBMS_OUTPUT.PUT_LINE('Colleagues Earning More: ' || v_more);
  DBMS_OUTPUT.PUT_LINE('=========================================');
END;
/
















-- ============================================
-- TASK G1: Plain SQL version of the E2 report
-- Student: Obay Eljinaid Benoof Abbas | ID: 28801
-- ============================================
-- One query returns the same figures as the E2 PL/SQL report.
-- COUNT(CASE ...) counts the high and low earners;
-- KEEP (DENSE_RANK FIRST ...) picks the name of the highest-paid employee.
SELECT COUNT(*)                                    AS total_employees,
       SUM(salary)                                 AS total_salary_bill,
       ROUND(AVG(salary), 2)                       AS avg_salary,
       COUNT(CASE WHEN salary > 75000 THEN 1 END)  AS high_earners,
       COUNT(CASE WHEN salary < 65000 THEN 1 END)  AS low_earners,
       MAX(first_name || ' ' || last_name)
         KEEP (DENSE_RANK FIRST ORDER BY salary DESC) AS highest_paid_name,
       MAX(salary)                                 AS highest_salary
FROM employees
WHERE department = 'Computer Science';