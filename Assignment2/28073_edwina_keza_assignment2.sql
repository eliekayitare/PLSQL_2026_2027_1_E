-- ============================================================
-- INSY 8311 - Assignment 2: PL/SQL Fundamentals
-- Student: Keza Edwina | ID: 28073
-- Run in SQL Developer as the LECTURER user (XEPDB1) with
-- "Run Script" (F5) so DBMS_OUTPUT appears in Script Output.
-- ============================================================
SET SERVEROUTPUT ON SIZE UNLIMITED

-- ===========================================
-- TASK A1(a): Department summary (plain SQL)
-- Student: Keza Edwina | ID: 28073
-- ===========================================
-- LEFT JOIN keeps departments that have no employees (e.g. English).
-- COUNT(e.employee_id) counts only real employee rows, so it gives 0
-- (not 1) for a department without employees.
-- The number of courses is a correlated subquery: it runs once per
-- department row and is NOT joined, so it cannot multiply the rows.
S
SELECT d.department_name,
       d.location,
       COUNT(e.employee_id)                 AS num_employees,
       NVL(SUM(e.salary), 0)                AS total_salary_bill,
       NVL(ROUND(AVG(e.salary), 2), 0)      AS avg_salary,
       (SELECT COUNT(*)
          FROM courses c
         WHERE c.department = d.department_name) AS num_courses
FROM   departments d
LEFT JOIN employees e ON e.department = d.department_name
GROUP BY d.department_name, d.location
ORDER BY total_salary_bill DESC;
-- ===========================================
-- TASK A1(b): Departments over budget (GROUP BY + HAVING)
-- Student: Keza Edwina | ID: 28073
-- ===========================================
-- HAVING filters AFTER grouping, so it can compare the group total
-- (SUM of salaries) with the department budget.
SELECT d.department_name,
       d.budget,
       SUM(e.salary)            AS total_salary_bill,
       SUM(e.salary) - d.budget AS amount_over_budget
FROM   departments d
JOIN   employees e ON e.department = d.department_name
GROUP BY d.department_name, d.budget
HAVING SUM(e.salary) > d.budget;

-- ===========================================
-- TASK B1: Variables and DBMS_OUTPUT
-- Student: Keza Edwina | ID: 28073
-- ===========================================
DECLARE
  v_course_name VARCHAR2(100) := 'Database Management Systems'; -- a course from COURSES
  v_credits     NUMBER(1)     := 4;                              -- between 1 and 5
  v_sem_start   DATE          := DATE '2024-09-01';
  v_heavy       BOOLEAN;
BEGIN
  -- BOOLEAN is TRUE when the course has 3 or more credits
  v_heavy := (v_credits >= 3);

  DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_name || '   Credits: ' || v_credits);
  -- DBMS_OUTPUT cannot print a BOOLEAN, so it is converted to text with CASE
  DBMS_OUTPUT.PUT_LINE('Semester Start: '
        || TO_CHAR(v_sem_start, 'DD-MON-YY', 'NLS_DATE_LANGUAGE=ENGLISH')
        || '   Heavy Course: '
        || CASE WHEN v_heavy THEN 'TRUE' ELSE 'FALSE' END);
END;
/

-- ===========================================
-- TASK B2: SELECT INTO with %TYPE
-- Student: Keza Edwina | ID: 28073
-- ===========================================
DECLARE
  -- %TYPE copies the data type of each column, so no guessing
  v_name    courses.course_name%TYPE;
  v_instr   courses.instructor%TYPE;
  v_credits courses.credits%TYPE;
  v_max     courses.max_students%TYPE;
BEGIN
  SELECT course_name, instructor, credits, max_students
  INTO   v_name, v_instr, v_credits, v_max
  FROM   courses
  WHERE  course_id = 110;

  DBMS_OUTPUT.PUT_LINE('Course      : ' || v_name);
  DBMS_OUTPUT.PUT_LINE('Instructor  : ' || v_instr);
  DBMS_OUTPUT.PUT_LINE('Credits     : ' || v_credits);
  DBMS_OUTPUT.PUT_LINE('Max Students: ' || v_max);

  IF v_max <= 25 THEN
    DBMS_OUTPUT.PUT_LINE('Limited seats available!');
  END IF;
END;
/

-- ===========================================
-- TASK B3: %ROWTYPE and years of service
-- Student: Keza Edwina | ID: 28073
-- ===========================================
DECLARE
  v_emp        employees%ROWTYPE;  -- holds the whole employee row
  v_hire_year  NUMBER(4);
  v_years      NUMBER(3);
BEGIN
  SELECT * INTO v_emp FROM employees WHERE employee_id = 22;

  v_hire_year := EXTRACT(YEAR FROM v_emp.hire_date);
  -- complete years = whole years between hire date and today
  v_years := TRUNC(MONTHS_BETWEEN(SYSDATE, v_emp.hire_date) / 12);

  DBMS_OUTPUT.PUT_LINE('Name      : ' || v_emp.first_name || ' ' || v_emp.last_name);
  DBMS_OUTPUT.PUT_LINE('Job Title : ' || v_emp.job_title);
  DBMS_OUTPUT.PUT_LINE('Department: ' || v_emp.department);
  DBMS_OUTPUT.PUT_LINE('Salary    : RWF ' || TO_CHAR(v_emp.salary, 'FM999,999,999'));
  DBMS_OUTPUT.PUT_LINE('Hire Year : ' || v_hire_year);
  DBMS_OUTPUT.PUT_LINE('Years worked at the university: ' || v_years);
END;
/

-- ===========================================
-- TASK C1: Employee Commission Checker (IF/ELSIF/ELSE)
-- Student: Keza Edwina | ID: 28073
-- ===========================================
DECLARE
  v_emp      employees%ROWTYPE;
  v_earnings NUMBER;
BEGIN
  SELECT * INTO v_emp FROM employees WHERE employee_id = 1;

  DBMS_OUTPUT.PUT_LINE('Employee: ' || v_emp.first_name || ' ' || v_emp.last_name);

  -- Exactly one message is printed: the first true branch wins
  IF v_emp.commission_pct IS NOT NULL AND v_emp.salary > 80000 THEN
    DBMS_OUTPUT.PUT_LINE('High-value manager with commission');
  ELSIF v_emp.commission_pct IS NOT NULL AND v_emp.salary <= 80000 THEN
    DBMS_OUTPUT.PUT_LINE('Manager with commission, standard tier');
  ELSIF v_emp.commission_pct IS NULL AND v_emp.salary > 90000 THEN
    DBMS_OUTPUT.PUT_LINE('Senior employee, consider adding a commission incentive');
  ELSE
    DBMS_OUTPUT.PUT_LINE('Standard employee profile');
  END IF;

  -- NVL turns a NULL commission into 0 so the arithmetic does not return NULL
  v_earnings := v_emp.salary + (v_emp.salary * NVL(v_emp.commission_pct, 0));
  DBMS_OUTPUT.PUT_LINE('Total potential earnings: RWF ' || TO_CHAR(v_earnings, 'FM999,999,999.00'));
END;
/

-- ===========================================
-- TASK C2: Course Availability Check
-- Student: Keza Edwina | ID: 28073
-- ===========================================
DECLARE
  v_name     courses.course_name%TYPE;
  v_max      courses.max_students%TYPE;
  v_enrolled NUMBER;
  v_status   VARCHAR2(60);
BEGIN
  SELECT course_name, max_students INTO v_name, v_max
  FROM   courses WHERE course_id = 103;

  -- current enrollment is counted from ENROLLMENTS, not typed in
  SELECT COUNT(*) INTO v_enrolled
  FROM   enrollments WHERE course_id = 103;

  IF v_enrolled < v_max * 0.5 THEN
    v_status := 'Open, plenty of seats available';
  ELSIF v_enrolled <= v_max * 0.8 THEN            -- 50% up to and including 80%
    v_status := 'Filling up, limited seats';
  ELSIF v_enrolled < v_max THEN                   -- above 80% but below capacity
    v_status := 'Almost full, enroll soon';
  ELSE                                            -- enrolled >= max_students
    v_status := 'FULL, enrollment closed';
  END IF;

  DBMS_OUTPUT.PUT_LINE('Course           : ' || v_name);
  DBMS_OUTPUT.PUT_LINE('Maximum capacity : ' || v_max);
  DBMS_OUTPUT.PUT_LINE('Current enrolment: ' || v_enrolled);
  DBMS_OUTPUT.PUT_LINE('Status           : ' || v_status);
END;
/

-- ===========================================
-- TASK C3: Student Age Check
-- Student: Keza Edwina | ID: 28073
-- ===========================================
DECLARE
  v_stu  students%ROWTYPE;
  v_age  NUMBER;
  v_year NUMBER(4);
BEGIN
  SELECT * INTO v_stu FROM students WHERE student_id = 1020;

  v_age  := TRUNC(MONTHS_BETWEEN(SYSDATE, v_stu.date_of_birth) / 12);
  v_year := EXTRACT(YEAR FROM v_stu.enrollment_date);

  DBMS_OUTPUT.PUT_LINE('Student: ' || v_stu.first_name || ' ' || v_stu.last_name
                       || ' | Age: ' || v_age);

  IF v_age < 18 THEN
    DBMS_OUTPUT.PUT_LINE('Minor student, parental consent required');
  ELSIF v_age <= 25 THEN
    DBMS_OUTPUT.PUT_LINE('Traditional student age');
  ELSE
    DBMS_OUTPUT.PUT_LINE('Mature student, eligible for the evening program');
  END IF;

  -- Separate IF: cohort note depends on the enrollment year only
  IF v_year = 2023 THEN
    DBMS_OUTPUT.PUT_LINE('First-year cohort (2023)');
  ELSE
    DBMS_OUTPUT.PUT_LINE('Joined in ' || v_year);
  END IF;
END;
/

-- ===========================================
-- TASK D1: Score to Grade (searched CASE statement)
-- Student: Keza Edwina | ID: 28073
-- ===========================================
DECLARE
  v_score    enrollments.score%TYPE;
  v_stored   enrollments.grade%TYPE;
  v_computed VARCHAR2(20);
BEGIN
  SELECT score, grade INTO v_score, v_stored
  FROM   enrollments WHERE enrollment_id = 5;

  -- Searched CASE: each WHEN holds its own condition. NULL is tested first
  -- because any comparison with NULL is never true.
  CASE
    WHEN v_score IS NULL THEN v_computed := 'Not yet graded';
    WHEN v_score >= 90   THEN v_computed := 'A';
    WHEN v_score >= 80   THEN v_computed := 'B';
    WHEN v_score >= 70   THEN v_computed := 'C';
    WHEN v_score >= 60   THEN v_computed := 'D';
    ELSE                      v_computed := 'F';
  END CASE;

  DBMS_OUTPUT.PUT_LINE('Score: ' || NVL(TO_CHAR(v_score), 'NULL')
                       || ' | Stored grade: ' || NVL(v_stored, 'NULL')
                       || ' | Computed grade: ' || v_computed);

  IF v_computed = v_stored THEN
    DBMS_OUTPUT.PUT_LINE('Grade match: YES');
  ELSE
    DBMS_OUTPUT.PUT_LINE('Grade match: NO (stored ' || NVL(v_stored, 'NULL')
                         || ', computed ' || v_computed || ')');
  END IF;
END;
/

-- ===========================================
-- TASK D2: Department Building Codes (simple CASE + CASE expression)
-- Student: Keza Edwina | ID: 28073
-- ===========================================
DECLARE
  v_dept departments%ROWTYPE;
  v_code VARCHAR2(40);
BEGIN
  SELECT * INTO v_dept FROM departments WHERE department_name = 'Computer Science';

  -- Simple CASE: one selector (department_name) compared with each WHEN value
  CASE v_dept.department_name
    WHEN 'Computer Science' THEN v_code := 'BLD-CS | ICT Wing';
    WHEN 'Mathematics'      THEN v_code := 'BLD-MT | Science Wing';
    WHEN 'Business'         THEN v_code := 'BLD-BS | Commerce Wing';
    WHEN 'Engineering'      THEN v_code := 'BLD-EN | Technical Wing';
    WHEN 'Psychology'       THEN v_code := 'BLD-PS | Humanities Wing';
    ELSE                         v_code := 'BLD-GN | General Wing';
  END CASE;

  DBMS_OUTPUT.PUT_LINE('Department   : ' || v_dept.department_name);
  DBMS_OUTPUT.PUT_LINE('Building code: ' || v_code);
  DBMS_OUTPUT.PUT_LINE('Budget       : RWF ' || TO_CHAR(v_dept.budget, 'FM999,999,999'));
  -- CASE expression used directly inside PUT_LINE (it returns a value)
  DBMS_OUTPUT.PUT_LINE('Budget status: ' ||
        CASE
          WHEN v_dept.budget > 600000  THEN 'Well Funded'
          WHEN v_dept.budget >= 400000 THEN 'Adequately Funded'
          ELSE 'Underfunded'
        END);
END;
/

-- ===========================================
-- TASK D3: Job Title Rank (searched CASE + IF)
-- Student: Keza Edwina | ID: 28073
-- ===========================================
DECLARE
  v_emp        employees%ROWTYPE;
  v_rank_no    NUMBER(1);
  v_rank_title VARCHAR2(30);
BEGIN
  SELECT * INTO v_emp FROM employees WHERE employee_id = 14;

  -- Order matters: the exact professor titles are tested before the LIKE patterns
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

  DBMS_OUTPUT.PUT_LINE('Employee  : ' || v_emp.first_name || ' ' || v_emp.last_name);
  DBMS_OUTPUT.PUT_LINE('Job Title : ' || v_emp.job_title);
  DBMS_OUTPUT.PUT_LINE('Rank      : ' || v_rank_no || ' (' || v_rank_title || ')');
  DBMS_OUTPUT.PUT_LINE('Salary    : RWF ' || TO_CHAR(v_emp.salary, 'FM999,999,999'));

  -- Rank 2 "or better" means rank number 2 or lower
  IF v_rank_no <= 2 AND v_emp.salary < 100000 THEN
    DBMS_OUTPUT.PUT_LINE('Promotion eligible');
  ELSE
    DBMS_OUTPUT.PUT_LINE('Not eligible for promotion yet');
  END IF;
END;
/

-- ===========================================
-- TASK E1: Basic LOOP - Tuition Fee Calculator
-- Student: Keza Edwina | ID: 28073
-- ===========================================
DECLARE
  c_rate          CONSTANT NUMBER := 150000;   -- RWF per credit
  c_target        CONSTANT NUMBER := 15;       -- stop at 15 credits or more
  v_course_id     courses.course_id%TYPE := 101;
  v_name          courses.course_name%TYPE;
  v_credits       courses.credits%TYPE;
  v_total_credits NUMBER := 0;
  v_total_tuition NUMBER := 0;
BEGIN
  LOOP
    -- fetch the next course in course_id order
    SELECT course_name, credits INTO v_name, v_credits
    FROM   courses WHERE course_id = v_course_id;

    v_total_credits := v_total_credits + v_credits;
    v_total_tuition := v_total_credits * c_rate;

    DBMS_OUTPUT.PUT_LINE('Added: ' || v_name || ' (' || v_credits || ') | Total: '
        || v_total_credits || ' credits | RWF ' || TO_CHAR(v_total_tuition, 'FM999,999,999'));

    EXIT WHEN v_total_credits >= c_target;   -- loop exit condition
    v_course_id := v_course_id + 1;
  END LOOP;

  DBMS_OUTPUT.PUT_LINE('--------------------------------------------');
  DBMS_OUTPUT.PUT_LINE('Final total credits : ' || v_total_credits);
  DBMS_OUTPUT.PUT_LINE('Final total tuition : RWF ' || TO_CHAR(v_total_tuition, 'FM999,999,999'));
  DBMS_OUTPUT.PUT_LINE('Average cost/credit : RWF '
        || TO_CHAR(v_total_tuition / v_total_credits, 'FM999,999,999'));
END;
/

-- ===========================================
-- TASK E2: WHILE Loop - Computer Science Salary Report
-- Student: Keza Edwina | ID: 28073
-- ===========================================
DECLARE
  -- explicit cursor over the Computer Science employees
  CURSOR c_cs IS
    SELECT first_name, last_name, salary
    FROM   employees
    WHERE  department = 'Computer Science'
    ORDER  BY employee_id;

  v_rec         c_cs%ROWTYPE;
  v_count       NUMBER := 0;
  v_total       NUMBER := 0;
  v_high        NUMBER := 0;   -- salary above 75,000
  v_low         NUMBER := 0;   -- salary below 65,000
  v_top_name    VARCHAR2(100);
  v_top_salary  NUMBER := -1;
BEGIN
  OPEN c_cs;
  FETCH c_cs INTO v_rec;                 -- first fetch BEFORE the loop
  WHILE c_cs%FOUND LOOP                  -- keep going while a row was found
    v_count := v_count + 1;
    v_total := v_total + v_rec.salary;

    IF v_rec.salary > 75000 THEN v_high := v_high + 1; END IF;
    IF v_rec.salary < 65000 THEN v_low  := v_low  + 1; END IF;

    -- track the highest-paid employee
    IF v_rec.salary > v_top_salary THEN
      v_top_salary := v_rec.salary;
      v_top_name   := v_rec.first_name || ' ' || v_rec.last_name;
    END IF;

    FETCH c_cs INTO v_rec;               -- next fetch at the END of each pass
  END LOOP;
  CLOSE c_cs;

  DBMS_OUTPUT.PUT_LINE('===== Computer Science Salary Report =====');
  DBMS_OUTPUT.PUT_LINE('Total Employees     : ' || v_count);
  DBMS_OUTPUT.PUT_LINE('Total Salary Bill   : RWF ' || TO_CHAR(v_total, 'FM999,999,999'));
  DBMS_OUTPUT.PUT_LINE('Average Salary      : RWF ' || TO_CHAR(ROUND(v_total / v_count, 2), 'FM999,999,999.00'));
  DBMS_OUTPUT.PUT_LINE('High Earners (>75k) : ' || v_high);
  DBMS_OUTPUT.PUT_LINE('Low Earners (<65k)  : ' || v_low);
  DBMS_OUTPUT.PUT_LINE('Highest Paid        : ' || v_top_name || ' - RWF ' || TO_CHAR(v_top_salary, 'FM999,999,999'));
  DBMS_OUTPUT.PUT_LINE('==========================================');
END;
/

-- ===========================================
-- TASK E3: FOR Loop - Academic Performance Table
-- Student: Keza Edwina | ID: 28073
-- ===========================================
DECLARE
  v_first    students.first_name%TYPE;
  v_last     students.last_name%TYPE;
  v_gpa      students.gpa%TYPE;
  v_enrolled NUMBER;
  v_label    VARCHAR2(20);
  v_load     VARCHAR2(20);
  v_printed  NUMBER := 0;
  v_summa    NUMBER := 0;
  v_magna    NUMBER := 0;
  v_cum      NUMBER := 0;
  v_satis    NUMBER := 0;
  v_prob     NUMBER := 0;
BEGIN
  FOR v_id IN 1001 .. 1010 LOOP          -- numeric FOR loop over student IDs
    SELECT first_name, last_name, gpa INTO v_first, v_last, v_gpa
    FROM   students WHERE student_id = v_id;

    SELECT COUNT(*) INTO v_enrolled
    FROM   enrollments WHERE student_id = v_id;

    -- performance label + running count per label
    CASE
      WHEN v_gpa >= 3.9 THEN v_label := 'Summa Cum Laude'; v_summa := v_summa + 1;
      WHEN v_gpa >= 3.7 THEN v_label := 'Magna Cum Laude'; v_magna := v_magna + 1;
      WHEN v_gpa >= 3.5 THEN v_label := 'Cum Laude';       v_cum   := v_cum   + 1;
      WHEN v_gpa >= 3.0 THEN v_label := 'Satisfactory';    v_satis := v_satis + 1;
      ELSE                   v_label := 'Probation';       v_prob  := v_prob  + 1;
    END CASE;

    -- course-load label from the number of enrollments
    CASE
      WHEN v_enrolled <= 1 THEN v_load := 'Under-enrolled';
      WHEN v_enrolled <= 3 THEN v_load := 'Normal Load';
      ELSE                      v_load := 'Full Load';
    END CASE;

    v_printed := v_printed + 1;
    DBMS_OUTPUT.PUT_LINE('ID:' || v_id || ' | ' || v_first || ' ' || v_last
        || ' | GPA:' || TO_CHAR(v_gpa, 'FM0.0') || ' | ' || v_label || ' | ' || v_load);
  END LOOP;

  DBMS_OUTPUT.PUT_LINE('--------------------------------------------');
  DBMS_OUTPUT.PUT_LINE('Students printed : ' || v_printed);
  DBMS_OUTPUT.PUT_LINE('Summa Cum Laude  : ' || v_summa);
  DBMS_OUTPUT.PUT_LINE('Magna Cum Laude  : ' || v_magna);
  DBMS_OUTPUT.PUT_LINE('Cum Laude        : ' || v_cum);
  DBMS_OUTPUT.PUT_LINE('Satisfactory     : ' || v_satis);
  DBMS_OUTPUT.PUT_LINE('Probation        : ' || v_prob);
END;
/

-- ===========================================
-- TASK F1: Combined Challenge - Employee Profile Report
-- Student: Keza Edwina | ID: 28073
-- ===========================================
DECLARE
  v_emp        employees%ROWTYPE;
  v_years      NUMBER;
  v_service    VARCHAR2(20);
  v_grade      NUMBER(1);
  v_raise      VARCHAR2(30);
  v_proposed   VARCHAR2(30);
  v_colleagues NUMBER := 0;
  v_max_sal    NUMBER := 0;
  v_earn_more  NUMBER := 0;
BEGIN
  -- STEP 1: Profile ------------------------------------------------------
  SELECT * INTO v_emp FROM employees WHERE employee_id = 5;
  v_years := MONTHS_BETWEEN(SYSDATE, v_emp.hire_date) / 12;

  IF v_years < 2 THEN
    v_service := 'Probationary';
  ELSIF v_years <= 5 THEN
    v_service := 'Confirmed';
  ELSE
    v_service := 'Senior Staff';
  END IF;

  -- STEP 2: Salary analysis ----------------------------------------------
  -- Pay grade ranges (my own design):
  --   Grade 1: salary below 50,000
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
    v_proposed := 'RWF ' || TO_CHAR(v_emp.salary * 1.10, 'FM999,999,999');
  ELSE
    v_raise    := 'No raise due';
    v_proposed := 'N/A';
  END IF;

  -- STEP 3: Department summary (FOR loop over Tom's department) -----------
  FOR r IN (SELECT employee_id, salary
            FROM   employees
            WHERE  department = v_emp.department) LOOP
    IF r.salary > v_max_sal THEN            -- highest salary in the department
      v_max_sal := r.salary;
    END IF;
    IF r.employee_id <> v_emp.employee_id THEN   -- colleagues exclude Tom
      v_colleagues := v_colleagues + 1;
      IF r.salary > v_emp.salary THEN
        v_earn_more := v_earn_more + 1;
      END IF;
    END IF;
  END LOOP;

  -- STEP 4: Report ---------------------------------------------------------
  DBMS_OUTPUT.PUT_LINE('========================================');
  DBMS_OUTPUT.PUT_LINE('        EMPLOYEE PROFILE REPORT');
  DBMS_OUTPUT.PUT_LINE('      AUCA Staff Records System');
  DBMS_OUTPUT.PUT_LINE('========================================');
  DBMS_OUTPUT.PUT_LINE('Employee: ' || v_emp.first_name || ' ' || v_emp.last_name
                       || ' (ID: ' || v_emp.employee_id || ')');
  DBMS_OUTPUT.PUT_LINE('Department: ' || v_emp.department);
  DBMS_OUTPUT.PUT_LINE('Job Title: ' || v_emp.job_title);
  DBMS_OUTPUT.PUT_LINE('Hire Date: ' || TO_CHAR(v_emp.hire_date, 'DD-MON-YY', 'NLS_DATE_LANGUAGE=ENGLISH')
                       || ' | Years of Service: ' || TO_CHAR(v_years, 'FM990.0'));
  DBMS_OUTPUT.PUT_LINE('Service Status: ' || v_service);
  DBMS_OUTPUT.PUT_LINE('Salary: RWF ' || TO_CHAR(v_emp.salary, 'FM999,999')
                       || ' | Pay Grade: ' || v_grade);
  DBMS_OUTPUT.PUT_LINE('Raise Status: ' || v_raise);
  DBMS_OUTPUT.PUT_LINE('Proposed Salary: ' || v_proposed);
  DBMS_OUTPUT.PUT_LINE('Dept. Colleagues: ' || v_colleagues);
  DBMS_OUTPUT.PUT_LINE('Dept. Highest Salary: RWF ' || TO_CHAR(v_max_sal, 'FM999,999'));
  DBMS_OUTPUT.PUT_LINE('Colleagues Earning More: ' || v_earn_more);
  DBMS_OUTPUT.PUT_LINE('========================================');
END;
/

-- ===========================================
-- TASK G1: One plain SQL query returning the E2 figures
-- Student: Keza Edwina | ID: 28073
-- ===========================================
-- Conditional COUNT(CASE ...) counts high/low earners in one pass.
-- KEEP (DENSE_RANK FIRST ORDER BY salary DESC) picks the name of the
-- employee with the highest salary without needing a subquery.
SELECT COUNT(*)                                  AS total_employees,
       SUM(salary)                               AS total_salary_bill,
       ROUND(AVG(salary), 2)                     AS avg_salary,
       COUNT(CASE WHEN salary > 75000 THEN 1 END) AS high_earners,
       COUNT(CASE WHEN salary < 65000 THEN 1 END) AS low_earners,
       MAX(first_name || ' ' || last_name)
         KEEP (DENSE_RANK FIRST ORDER BY salary DESC) AS highest_paid_name,
       MAX(salary)                               AS highest_salary
FROM   employees
WHERE  department = 'Computer Science';
