SET SERVEROUTPUT ON SIZE UNLIMITED;
SET LINESIZE 200;

-- ===========================================
-- TASK A1(a): Department overview (plain SQL)
-- Student: Nelia Pius Okumu | ID: 28215
-- ===========================================
-- LEFT JOIN keeps departments that have no employees (counts/sums show 0 via NVL).
-- The course count uses a correlated subquery so it is NOT multiplied by the
-- number of employees (joining both tables would duplicate rows).
SELECT d.department_name,
       d.location,
       COUNT(e.employee_id)                 AS num_employees,
       NVL(SUM(e.salary), 0)                AS total_salary_bill,
       NVL(ROUND(AVG(e.salary), 2), 0)      AS avg_salary,
       (SELECT COUNT(*)
          FROM courses c
         WHERE c.department = d.department_name) AS num_courses
FROM   departments d
LEFT JOIN employees e
       ON e.department = d.department_name
GROUP BY d.department_id, d.department_name, d.location
ORDER BY total_salary_bill DESC;

-- ===========================================
-- TASK A1(b): Departments over budget (plain SQL)
-- Student: Nelia Pius Okumu | ID: 28215
-- ===========================================
-- GROUP BY the department, then HAVING filters on the aggregated salary bill.
SELECT d.department_name,
       d.budget,
       SUM(e.salary)            AS total_salary_bill,
       SUM(e.salary) - d.budget AS amount_over_budget
FROM   departments d
JOIN   employees e
       ON e.department = d.department_name
GROUP BY d.department_name, d.budget
HAVING SUM(e.salary) > d.budget;


-- ===========================================
-- TASK B1: Variables and DBMS_OUTPUT
-- Student: Nelia Pius Okumu | ID: 28215
-- ===========================================
DECLARE
  -- Variables required by the task
  v_course_name VARCHAR2(100);
  v_credits     NUMBER(1);
  v_start_date  DATE := DATE '2024-09-01';
  v_heavy       BOOLEAN;
  v_heavy_txt   VARCHAR2(5);
BEGIN
  -- Take a real course from the COURSES table (course_id 102)
  SELECT course_name, credits
    INTO v_course_name, v_credits
    FROM courses
   WHERE course_id = 102;

  -- Heavy course if credits are 3 or more
  v_heavy := (v_credits >= 3);

  -- DBMS_OUTPUT cannot print BOOLEAN, so convert it to text first
  IF v_heavy THEN
    v_heavy_txt := 'TRUE';
  ELSE
    v_heavy_txt := 'FALSE';
  END IF;

  DBMS_OUTPUT.PUT_LINE('Course: '         || v_course_name);
  DBMS_OUTPUT.PUT_LINE('Credits: '        || v_credits);
  DBMS_OUTPUT.PUT_LINE('Semester Start: ' || TO_CHAR(v_start_date, 'DD-MON-YY'));
  DBMS_OUTPUT.PUT_LINE('Heavy Course: '   || v_heavy_txt);
END;
/

-- ===========================================
-- TASK B2: SELECT INTO with %TYPE
-- Student: Nelia Pius Okumu | ID: 28215
-- ===========================================
DECLARE
  -- %TYPE makes each variable match its column's data type
  v_name     courses.course_name%TYPE;
  v_instr    courses.instructor%TYPE;
  v_credits  courses.credits%TYPE;
  v_max      courses.max_students%TYPE;
BEGIN
  SELECT course_name, instructor, credits, max_students
    INTO v_name, v_instr, v_credits, v_max
    FROM courses
   WHERE course_id = 110;

  DBMS_OUTPUT.PUT_LINE('Course: '       || v_name);
  DBMS_OUTPUT.PUT_LINE('Instructor: '   || v_instr);
  DBMS_OUTPUT.PUT_LINE('Credits: '      || v_credits);
  DBMS_OUTPUT.PUT_LINE('Max Students: ' || v_max);

  -- 25 or fewer seats = limited seats
  IF v_max <= 25 THEN
    DBMS_OUTPUT.PUT_LINE('Limited seats available!');
  END IF;
END;
/

-- ===========================================
-- TASK B3: %ROWTYPE
-- Student: Nelia Pius Okumu | ID: 28215
-- ===========================================
DECLARE
  -- One variable that holds the whole EMPLOYEES row
  v_emp   employees%ROWTYPE;
  v_years NUMBER;
BEGIN
  SELECT *
    INTO v_emp
    FROM employees
   WHERE employee_id = 22;

  -- Complete years worked = whole years between hire_date and today
  v_years := TRUNC(MONTHS_BETWEEN(SYSDATE, v_emp.hire_date) / 12);

  DBMS_OUTPUT.PUT_LINE('Name: '       || v_emp.first_name || ' ' || v_emp.last_name);
  DBMS_OUTPUT.PUT_LINE('Department: ' || v_emp.department);
  DBMS_OUTPUT.PUT_LINE('Salary: RWF ' || TO_CHAR(v_emp.salary, 'FM999,999,999'));
  DBMS_OUTPUT.PUT_LINE('Hire Year: '  || EXTRACT(YEAR FROM v_emp.hire_date));
  DBMS_OUTPUT.PUT_LINE('Complete Years of Service: ' || v_years);
END;
/

-- ===========================================
-- TASK C1: Employee Commission Checker (IF/ELSIF/ELSE)
-- Student: Nelia Pius Okumu | ID: 28215
-- ===========================================
DECLARE
  v_emp   employees%ROWTYPE;
  v_total NUMBER;
BEGIN
  SELECT * INTO v_emp FROM employees WHERE employee_id = 1;

  DBMS_OUTPUT.PUT_LINE('Employee: ' || v_emp.first_name || ' ' || v_emp.last_name);

  -- Exactly one message is printed
  IF v_emp.commission_pct IS NOT NULL AND v_emp.salary > 80000 THEN
    DBMS_OUTPUT.PUT_LINE('High-value manager with commission');
  ELSIF v_emp.commission_pct IS NOT NULL AND v_emp.salary <= 80000 THEN
    DBMS_OUTPUT.PUT_LINE('Manager with commission, standard tier');
  ELSIF v_emp.commission_pct IS NULL AND v_emp.salary > 90000 THEN
    DBMS_OUTPUT.PUT_LINE('Senior employee, consider adding a commission incentive');
  ELSE
    DBMS_OUTPUT.PUT_LINE('Standard employee profile');
  END IF;

  -- NVL treats a missing commission as 0
  v_total := v_emp.salary + (v_emp.salary * NVL(v_emp.commission_pct, 0));
  DBMS_OUTPUT.PUT_LINE('Total potential earnings: RWF ' || TO_CHAR(v_total, 'FM999,999,990.00'));
END;
/

-- ===========================================
-- TASK C2: Course Availability Check (IF/ELSIF)
-- Student: Nelia Pius Okumu | ID: 28215
-- ===========================================
DECLARE
  v_name     courses.course_name%TYPE;
  v_max      courses.max_students%TYPE;
  v_enrolled NUMBER;
  v_status   VARCHAR2(60);
BEGIN
  SELECT course_name, max_students
    INTO v_name, v_max
    FROM courses
   WHERE course_id = 103;

  -- Count current enrollments for this course from ENROLLMENTS
  SELECT COUNT(*)
    INTO v_enrolled
    FROM enrollments
   WHERE course_id = 103;

  -- Thresholds follow the task text (50% and 80% of capacity)
  IF v_enrolled < v_max * 0.5 THEN
    v_status := 'Open, plenty of seats available';
  ELSIF v_enrolled <= v_max * 0.8 THEN
    v_status := 'Filling up, limited seats';
  ELSIF v_enrolled < v_max THEN
    v_status := 'Almost full, enroll soon';
  ELSE
    v_status := 'FULL, enrollment closed';
  END IF;

  DBMS_OUTPUT.PUT_LINE('Course: '             || v_name);
  DBMS_OUTPUT.PUT_LINE('Maximum Capacity: '   || v_max);
  DBMS_OUTPUT.PUT_LINE('Current Enrollment: ' || v_enrolled);
  DBMS_OUTPUT.PUT_LINE('Availability: '       || v_status);
END;
/

-- ===========================================
-- TASK C3: Student Age Check (IF/ELSIF/ELSE)
-- Student: Nelia Pius Okumu | ID: 28215
-- ===========================================
DECLARE
  v_stu students%ROWTYPE;
  v_age NUMBER;
BEGIN
  SELECT * INTO v_stu FROM students WHERE student_id = 1020;

  -- Age in whole years
  v_age := TRUNC(MONTHS_BETWEEN(SYSDATE, v_stu.date_of_birth) / 12);

  DBMS_OUTPUT.PUT_LINE('Student: ' || v_stu.first_name || ' ' || v_stu.last_name);
  DBMS_OUTPUT.PUT_LINE('Age: ' || v_age);

  IF v_age < 18 THEN
    DBMS_OUTPUT.PUT_LINE('Minor student, parental consent required');
  ELSIF v_age <= 25 THEN
    DBMS_OUTPUT.PUT_LINE('Traditional student age');
  ELSE
    DBMS_OUTPUT.PUT_LINE('Mature student, eligible for the evening program');
  END IF;

  -- Separate IF for the cohort note
  IF EXTRACT(YEAR FROM v_stu.enrollment_date) = 2023 THEN
    DBMS_OUTPUT.PUT_LINE('First-year cohort (2023)');
  ELSE
    DBMS_OUTPUT.PUT_LINE('Joined in ' || EXTRACT(YEAR FROM v_stu.enrollment_date));
  END IF;
END;
/

-- ===========================================
-- TASK D1: Score to Grade Conversion (searched CASE)
-- Student: Nelia Pius Okumu | ID: 28215
-- ===========================================
DECLARE
  v_score    enrollments.score%TYPE;
  v_stored   enrollments.grade%TYPE;
  v_computed VARCHAR2(20);
BEGIN
  SELECT score, grade
    INTO v_score, v_stored
    FROM enrollments
   WHERE enrollment_id = 5;

  -- Searched CASE: each WHEN holds its own condition; NULL is checked first
  CASE
    WHEN v_score IS NULL THEN v_computed := 'Not yet graded';
    WHEN v_score >= 90   THEN v_computed := 'A';
    WHEN v_score >= 80   THEN v_computed := 'B';
    WHEN v_score >= 70   THEN v_computed := 'C';
    WHEN v_score >= 60   THEN v_computed := 'D';
    ELSE                      v_computed := 'F';
  END CASE;

  DBMS_OUTPUT.PUT_LINE('Score: '          || NVL(TO_CHAR(v_score), 'NULL'));
  DBMS_OUTPUT.PUT_LINE('Stored grade: '   || NVL(v_stored, 'NULL'));
  DBMS_OUTPUT.PUT_LINE('Computed grade: ' || v_computed);

  IF v_stored = v_computed THEN
    DBMS_OUTPUT.PUT_LINE('Grade match: YES');
  ELSE
    DBMS_OUTPUT.PUT_LINE('Grade match: NO (stored ' || NVL(v_stored, 'NULL') ||
                         ', computed ' || v_computed || ')');
  END IF;
END;
/

-- ===========================================
-- TASK D2: Department Building Codes (simple CASE + CASE expression)
-- Student: Nelia Pius Okumu | ID: 28215
-- ===========================================
DECLARE
  v_dept DEPARTMENTS%ROWTYPE;
  v_code VARCHAR2(40);
BEGIN
  SELECT * INTO v_dept
    FROM departments
   WHERE department_name = 'Computer Science';

  -- Simple CASE: compares one expression (department_name) to fixed values
  CASE v_dept.department_name
    WHEN 'Computer Science' THEN v_code := 'BLD-CS | ICT Wing';
    WHEN 'Mathematics'      THEN v_code := 'BLD-MT | Science Wing';
    WHEN 'Business'         THEN v_code := 'BLD-BS | Commerce Wing';
    WHEN 'Engineering'      THEN v_code := 'BLD-EN | Technical Wing';
    WHEN 'Psychology'       THEN v_code := 'BLD-PS | Humanities Wing';
    ELSE                         v_code := 'BLD-GN | General Wing';
  END CASE;

  DBMS_OUTPUT.PUT_LINE('Department: ' || v_dept.department_name);
  DBMS_OUTPUT.PUT_LINE('Building Code: ' || v_code);
  DBMS_OUTPUT.PUT_LINE('Budget: RWF ' || TO_CHAR(v_dept.budget, 'FM999,999,999'));

  -- CASE expression used inside PUT_LINE
  DBMS_OUTPUT.PUT_LINE('Budget Status: ' ||
    CASE
      WHEN v_dept.budget > 600000 THEN 'Well Funded'
      WHEN v_dept.budget >= 400000 THEN 'Adequately Funded'
      ELSE 'Underfunded'
    END);
END;
/

-- ===========================================
-- TASK D3: Job Title Rank (searched CASE + IF)
-- Student: Nelia Pius Okumu | ID: 28215
-- ===========================================
DECLARE
  v_emp        employees%ROWTYPE;
  v_rank       NUMBER;
  v_rank_title VARCHAR2(30);
BEGIN
  SELECT * INTO v_emp FROM employees WHERE employee_id = 14;

  -- Searched CASE on job_title; LIKE handles "contains" conditions
  CASE
    WHEN v_emp.job_title = 'Full Professor' THEN
      v_rank := 1; v_rank_title := 'Senior Academic';
    WHEN v_emp.job_title = 'Associate Professor' THEN
      v_rank := 2; v_rank_title := 'Mid Academic';
    WHEN v_emp.job_title = 'Assistant Professor' THEN
      v_rank := 3; v_rank_title := 'Junior Academic';
    WHEN v_emp.job_title LIKE '%Developer%' OR v_emp.job_title LIKE '%Engineer%' THEN
      v_rank := 4; v_rank_title := 'Technical Staff';
    WHEN v_emp.job_title LIKE '%Admin%' OR v_emp.job_title LIKE '%Coordinator%' THEN
      v_rank := 5; v_rank_title := 'Administrative Staff';
    ELSE
      v_rank := 6; v_rank_title := 'General Staff';
  END CASE;

  DBMS_OUTPUT.PUT_LINE('Employee: ' || v_emp.first_name || ' ' || v_emp.last_name);
  DBMS_OUTPUT.PUT_LINE('Job Title: ' || v_emp.job_title);
  DBMS_OUTPUT.PUT_LINE('Rank: '      || v_rank);
  DBMS_OUTPUT.PUT_LINE('Rank Title: '|| v_rank_title);
  DBMS_OUTPUT.PUT_LINE('Salary: RWF '|| TO_CHAR(v_emp.salary, 'FM999,999,999'));

  -- Rank 2 or better (1 or 2) and salary below 100,000
  IF v_rank <= 2 AND v_emp.salary < 100000 THEN
    DBMS_OUTPUT.PUT_LINE('Promotion eligible');
  ELSE
    DBMS_OUTPUT.PUT_LINE('Not eligible for promotion yet');
  END IF;
END;
/

-- ===========================================
-- TASK E1: Basic LOOP - Tuition Fee Calculator
-- Student: Nelia Pius Okumu | ID: 28215
-- ===========================================
DECLARE
  c_fee_per_credit CONSTANT NUMBER := 150000;
  v_course_id      courses.course_id%TYPE := 101;   -- start at 101 as given
  v_name           courses.course_name%TYPE;
  v_credits        courses.credits%TYPE;
  v_max_id         courses.course_id%TYPE;
  v_total_credits  NUMBER := 0;
  v_total_tuition  NUMBER := 0;
BEGIN
  -- Highest course_id, used as a safety stop so the loop can never run past the table
  SELECT MAX(course_id) INTO v_max_id FROM courses;

  LOOP
    SELECT course_name, credits
      INTO v_name, v_credits
      FROM courses
     WHERE course_id = v_course_id;

    -- Running totals
    v_total_credits := v_total_credits + v_credits;
    v_total_tuition := v_total_tuition + (v_credits * c_fee_per_credit);

    DBMS_OUTPUT.PUT_LINE('Added: ' || v_name || ' (' || v_credits || ')' ||
                         ' | Total: ' || v_total_credits || ' credits' ||
                         ' | RWF ' || TO_CHAR(v_total_tuition, 'FM999,999,999'));

    -- Stop at 15+ credits (or if there are no more courses)
    EXIT WHEN v_total_credits >= 15 OR v_course_id >= v_max_id;

    v_course_id := v_course_id + 1;
  END LOOP;

  DBMS_OUTPUT.PUT_LINE('-----------------------------------------');
  DBMS_OUTPUT.PUT_LINE('Final total credits: ' || v_total_credits);
  DBMS_OUTPUT.PUT_LINE('Final total tuition: RWF ' || TO_CHAR(v_total_tuition, 'FM999,999,999'));
  DBMS_OUTPUT.PUT_LINE('Average cost per credit: RWF ' ||
                       TO_CHAR(v_total_tuition / v_total_credits, 'FM999,999,999'));
END;
/

-- ===========================================
-- TASK E2: WHILE Loop - Department Salary Report
-- Student: Nelia Pius Okumu | ID: 28215
-- ===========================================
DECLARE
  -- Explicit cursor over the Computer Science employees
  CURSOR c_emp IS
    SELECT *
      FROM employees
     WHERE department = 'Computer Science'
     ORDER BY employee_id;

  v_emp       c_emp%ROWTYPE;
  v_count     NUMBER := 0;
  v_total     NUMBER := 0;
  v_high      NUMBER := 0;
  v_low       NUMBER := 0;
  v_top_name  VARCHAR2(120);
  v_top_sal   employees.salary%TYPE := 0;
  v_avg       NUMBER := 0;
BEGIN
  OPEN c_emp;
  FETCH c_emp INTO v_emp;

  -- WHILE loop runs as long as the last FETCH found a row
  WHILE c_emp%FOUND LOOP
    v_count := v_count + 1;
    v_total := v_total + v_emp.salary;

    IF v_emp.salary > 75000 THEN v_high := v_high + 1; END IF;
    IF v_emp.salary < 65000 THEN v_low  := v_low  + 1; END IF;

    -- Track the highest paid employee
    IF v_emp.salary > v_top_sal THEN
      v_top_sal  := v_emp.salary;
      v_top_name := v_emp.first_name || ' ' || v_emp.last_name;
    END IF;

    FETCH c_emp INTO v_emp;
  END LOOP;
  CLOSE c_emp;

  IF v_count > 0 THEN
    v_avg := v_total / v_count;
  END IF;

  DBMS_OUTPUT.PUT_LINE('----- Computer Science Salary Report -----');
  DBMS_OUTPUT.PUT_LINE('Total Employees: '    || v_count);
  DBMS_OUTPUT.PUT_LINE('Total Salary Bill: RWF ' || TO_CHAR(v_total, 'FM999,999,999'));
  DBMS_OUTPUT.PUT_LINE('Average Salary: RWF ' || TO_CHAR(v_avg, 'FM999,999,990.00'));
  DBMS_OUTPUT.PUT_LINE('High Earners (>75k): ' || v_high);
  DBMS_OUTPUT.PUT_LINE('Low Earners (<65k): '  || v_low);
  DBMS_OUTPUT.PUT_LINE('Highest Paid: ' || v_top_name || ' - RWF ' || TO_CHAR(v_top_sal, 'FM999,999,999'));
  DBMS_OUTPUT.PUT_LINE('-------------------------------------------');
END;
/

-- ===========================================
-- TASK E3: FOR Loop - Academic Performance Table
-- Student: Nelia Pius Okumu | ID: 28215
-- ===========================================
DECLARE
  v_first   students.first_name%TYPE;
  v_last    students.last_name%TYPE;
  v_gpa     students.gpa%TYPE;
  v_enroll  NUMBER;
  v_label   VARCHAR2(30);
  v_load    VARCHAR2(20);
  v_printed NUMBER := 0;
  v_summa   NUMBER := 0;
  v_magna   NUMBER := 0;
  v_cum     NUMBER := 0;
  v_satis   NUMBER := 0;
  v_prob    NUMBER := 0;
BEGIN
  -- Numeric FOR loop over the student IDs 1001 to 1010
  FOR i IN 1001 .. 1010 LOOP
    SELECT first_name, last_name, gpa
      INTO v_first, v_last, v_gpa
      FROM students
     WHERE student_id = i;

    SELECT COUNT(*) INTO v_enroll FROM enrollments WHERE student_id = i;

    -- CASE 1: performance label (also counts each label)
    CASE
      WHEN v_gpa >= 3.9 THEN v_label := 'Summa Cum Laude'; v_summa := v_summa + 1;
      WHEN v_gpa >= 3.7 THEN v_label := 'Magna Cum Laude'; v_magna := v_magna + 1;
      WHEN v_gpa >= 3.5 THEN v_label := 'Cum Laude';       v_cum   := v_cum   + 1;
      WHEN v_gpa >= 3.0 THEN v_label := 'Satisfactory';    v_satis := v_satis + 1;
      ELSE                   v_label := 'Probation';       v_prob  := v_prob  + 1;
    END CASE;

    -- CASE 2: course load
    CASE
      WHEN v_enroll <= 1 THEN v_load := 'Under-enrolled';
      WHEN v_enroll <= 3 THEN v_load := 'Normal Load';
      ELSE                    v_load := 'Full Load';
    END CASE;

    DBMS_OUTPUT.PUT_LINE('ID:' || i || ' | ' || v_first || ' ' || v_last ||
                         ' | GPA:' || TO_CHAR(v_gpa) || ' | ' || v_label ||
                         ' | ' || v_load);
    v_printed := v_printed + 1;
  END LOOP;

  DBMS_OUTPUT.PUT_LINE('-----------------------------------------');
  DBMS_OUTPUT.PUT_LINE('Students printed: ' || v_printed);
  DBMS_OUTPUT.PUT_LINE('Summa Cum Laude: ' || v_summa);
  DBMS_OUTPUT.PUT_LINE('Magna Cum Laude: ' || v_magna);
  DBMS_OUTPUT.PUT_LINE('Cum Laude: '       || v_cum);
  DBMS_OUTPUT.PUT_LINE('Satisfactory: '    || v_satis);
  DBMS_OUTPUT.PUT_LINE('Probation: '       || v_prob);
END;
/

-- ===========================================
-- TASK F1: Employee Profile Report (combined challenge)
-- Student: Nelia Pius Okumu | ID: 28215
-- ===========================================
DECLARE
  v_emp          employees%ROWTYPE;
  v_years        NUMBER;
  v_status       VARCHAR2(20);
  v_grade        NUMBER;
  v_raise        VARCHAR2(30);
  v_proposed     VARCHAR2(20);
  v_colleagues   NUMBER := 0;
  v_dept_max     employees.salary%TYPE := 0;
  v_earn_more    NUMBER := 0;
BEGIN
  -- STEP 1: Profile (%ROWTYPE + years of service + IF/ELSIF/ELSE)
  SELECT * INTO v_emp FROM employees WHERE employee_id = 5;
  v_years := MONTHS_BETWEEN(SYSDATE, v_emp.hire_date) / 12;

  IF v_years < 2 THEN
    v_status := 'Probationary';
  ELSIF v_years <= 5 THEN
    v_status := 'Confirmed';
  ELSE
    v_status := 'Senior Staff';
  END IF;

  -- STEP 2: Salary analysis
  -- Pay grade ranges (my design):
  --   Grade 1: salary < 50,000
  --   Grade 2: 50,000 to 64,999
  --   Grade 3: 65,000 to 79,999
  --   Grade 4: 80,000 to 94,999
  --   Grade 5: 95,000 and above
  CASE
    WHEN v_emp.salary < 50000 THEN v_grade := 1;
    WHEN v_emp.salary < 65000 THEN v_grade := 2;
    WHEN v_emp.salary < 80000 THEN v_grade := 3;
    WHEN v_emp.salary < 95000 THEN v_grade := 4;
    ELSE                           v_grade := 5;
  END CASE;

  IF v_years > 3 AND v_emp.salary < 85000 THEN
    v_raise    := 'Raise recommended';
    v_proposed := TO_CHAR(v_emp.salary * 1.10, 'FM999,999');
  ELSE
    v_raise    := 'No raise due';
    v_proposed := 'N/A';
  END IF;

  -- STEP 3: Department summary (FOR loop over Tom's department)
  FOR r IN (SELECT employee_id, salary
              FROM employees
             WHERE department = v_emp.department) LOOP
    -- highest salary across the whole department
    IF r.salary > v_dept_max THEN
      v_dept_max := r.salary;
    END IF;

    -- colleagues = everyone except Tom
    IF r.employee_id <> v_emp.employee_id THEN
      v_colleagues := v_colleagues + 1;
      IF r.salary > v_emp.salary THEN
        v_earn_more := v_earn_more + 1;
      END IF;
    END IF;
  END LOOP;

  -- STEP 4: Report
  DBMS_OUTPUT.PUT_LINE('========================================');
  DBMS_OUTPUT.PUT_LINE('EMPLOYEE PROFILE REPORT');
  DBMS_OUTPUT.PUT_LINE('AUCA Staff Records System');
  DBMS_OUTPUT.PUT_LINE('========================================');
  DBMS_OUTPUT.PUT_LINE('Employee: ' || v_emp.first_name || ' ' || v_emp.last_name ||
                       ' (ID: ' || v_emp.employee_id || ')');
  DBMS_OUTPUT.PUT_LINE('Department: ' || v_emp.department);
  DBMS_OUTPUT.PUT_LINE('Job Title: '  || v_emp.job_title);
  DBMS_OUTPUT.PUT_LINE('Hire Date: ' || TO_CHAR(v_emp.hire_date, 'DD-MON-YY') ||
                       ' | Years of Service: ' || TO_CHAR(v_years, 'FM990.0'));
  DBMS_OUTPUT.PUT_LINE('Service Status: ' || v_status);
  DBMS_OUTPUT.PUT_LINE('----------------------------------------');
  DBMS_OUTPUT.PUT_LINE('Salary: RWF ' || TO_CHAR(v_emp.salary, 'FM999,999') ||
                       ' | Pay Grade: ' || v_grade);
  DBMS_OUTPUT.PUT_LINE('Raise Status: ' || v_raise);
  DBMS_OUTPUT.PUT_LINE('Proposed Salary: RWF ' || v_proposed);
  DBMS_OUTPUT.PUT_LINE('----------------------------------------');
  DBMS_OUTPUT.PUT_LINE('Dept. Colleagues: ' || v_colleagues);
  DBMS_OUTPUT.PUT_LINE('Dept. Highest Salary: RWF ' || TO_CHAR(v_dept_max, 'FM999,999'));
  DBMS_OUTPUT.PUT_LINE('Colleagues Earning More: ' || v_earn_more);
  DBMS_OUTPUT.PUT_LINE('========================================');
END;
/

-- ===========================================
-- TASK G1: Same figures as E2 in one plain SQL query
-- Student: Nelia Pius Okumu | ID: 28215
-- ===========================================
-- Conditional SUM(CASE ...) counts the high/low earners; KEEP (DENSE_RANK LAST)
-- picks the name belonging to the maximum salary in the same pass over the table.
SELECT COUNT(*) AS total_employees,
       SUM(salary) AS total_salary_bill,
       ROUND(AVG(salary), 2) AS average_salary,
       SUM(CASE WHEN salary > 75000 THEN 1 ELSE 0 END) AS high_earners,
       SUM(CASE WHEN salary < 65000 THEN 1 ELSE 0 END) AS low_earners,
       MAX(first_name || ' ' || last_name)
           KEEP (DENSE_RANK LAST ORDER BY salary) AS highest_paid_name,
       MAX(salary) AS highest_paid_salary
FROM   employees
WHERE  department = 'Computer Science';

