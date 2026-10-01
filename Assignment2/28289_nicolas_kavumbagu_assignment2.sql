-- ============================================================
-- INSY 8311 - Assignment 2: PL/SQL Fundamentals
-- Schema: LECTURER @ XEPDB1 | Run with: SET SERVEROUTPUT ON
-- ============================================================
SET SERVEROUTPUT ON;

-- ===========================================
-- TASK A1(a): Department overview (LEFT JOIN + correlated subquery)
-- Student: Kavumbagu Nicolas | ID: 28289
-- ===========================================
-- LEFT JOIN keeps departments that have no employees (they show 0).
-- The course count is a correlated subquery, so it is computed
-- separately from the employee join and is not multiplied by it.
-- NVL turns the NULL aggregates of empty departments into 0.
SELECT d.department_name,
d.location,
COUNT(e.employee_id) AS num_employees,
NVL(SUM(e.salary), 0) AS total_salary_bill,
NVL(ROUND(AVG(e.salary), 2), 0) AS avg_salary,
(SELECT COUNT(*)
FROM courses c
WHERE c.department = d.department_name) AS num_courses
FROM   departments d
LEFT JOIN employees e ON e.department = d.department_name
GROUP BY d.department_id, d.department_name, d.location
ORDER BY total_salary_bill DESC, d.department_name;

-- ===========================================
-- TASK A1(b): Departments over budget (GROUP BY + HAVING)
-- Student: Kavumbagu Nicolas | ID: 28289
-- ===========================================
-- HAVING filters on the aggregated salary bill, which WHERE cannot do.
SELECT d.department_name, d.budget,
SUM(e.salary)  AS total_salary_bill,
SUM(e.salary) - d.budget AS over_budget
FROM   departments d
JOIN   employees e ON e.department = d.department_name
GROUP BY d.department_name, d.budget
HAVING SUM(e.salary) > d.budget
ORDER BY over_budget DESC;

-- ===========================================
-- TASK B1: Variables and DBMS_OUTPUT
-- Student: Kavumbagu Nicolas | ID: 28289
-- ===========================================
DECLARE
  v_course_name    VARCHAR2(100) := 'Database Management Systems';
  v_credits        NUMBER(1)     := 4;
  v_semester_start DATE          := DATE '2024-09-01';
  v_heavy          BOOLEAN;
BEGIN
  v_heavy := (v_credits >= 3);   -- heavy course = 3 credits or more

  DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_name || '   Credits: ' || v_credits);
  DBMS_OUTPUT.PUT_LINE('Semester Start: ' ||
        UPPER(TO_CHAR(v_semester_start, 'DD-MON-YY', 'NLS_DATE_LANGUAGE=ENGLISH')) ||
        '   Heavy Course: ' || CASE WHEN v_heavy THEN 'TRUE' ELSE 'FALSE' END);
END;
/

-- ===========================================
-- TASK B2: SELECT INTO with %TYPE
-- Student: Kavumbagu Nicolas | ID: 28289
-- ===========================================
-- Each variable copies the data type of its column via %TYPE.
DECLARE
  v_name    courses.course_name%TYPE;
  v_instr   courses.instructor%TYPE;
  v_credits courses.credits%TYPE;
  v_max     courses.max_students%TYPE;
BEGIN
  SELECT course_name, instructor, credits, max_students
  INTO   v_name, v_instr, v_credits, v_max
  FROM   courses
  WHERE  course_id = 110;

  DBMS_OUTPUT.PUT_LINE('Course:       ' || v_name);
  DBMS_OUTPUT.PUT_LINE('Instructor:   ' || v_instr);
  DBMS_OUTPUT.PUT_LINE('Credits:      ' || v_credits);
  DBMS_OUTPUT.PUT_LINE('Max Students: ' || v_max);

  IF v_max <= 25 THEN
    DBMS_OUTPUT.PUT_LINE('Limited seats available!');
  END IF;
EXCEPTION
  WHEN NO_DATA_FOUND THEN
    DBMS_OUTPUT.PUT_LINE('Course 110 not found.');
END;
/

-- ===========================================
-- TASK B3: %ROWTYPE and years of service
-- Student: Kavumbagu Nicolas | ID: 28289
-- ===========================================
-- v_emp holds the whole EMPLOYEES row for employee 22.
DECLARE
  v_emp   employees%ROWTYPE;
  v_years NUMBER;
BEGIN
  SELECT * INTO v_emp FROM employees WHERE employee_id = 22;

  -- Complete years worked = whole years between hire date and today
  v_years := TRUNC(MONTHS_BETWEEN(SYSDATE, v_emp.hire_date) / 12);

  DBMS_OUTPUT.PUT_LINE('Name:       ' || v_emp.first_name || ' ' || v_emp.last_name);
  DBMS_OUTPUT.PUT_LINE('Department: ' || v_emp.department);
  DBMS_OUTPUT.PUT_LINE('Salary:     RWF ' || TO_CHAR(v_emp.salary, 'FM999,999,999'));
  DBMS_OUTPUT.PUT_LINE('Hire Year:  ' || EXTRACT(YEAR FROM v_emp.hire_date));
  DBMS_OUTPUT.PUT_LINE('Complete years of service: ' || v_years);
EXCEPTION
  WHEN NO_DATA_FOUND THEN
    DBMS_OUTPUT.PUT_LINE('Employee 22 not found.');
END;
/

-- ===========================================
-- TASK C1: Employee Commission Checker (IF/ELSIF/ELSE)
-- Student: Kavumbagu Nicolas | ID: 28289
-- ===========================================
-- Exactly one message is printed: the first true branch wins.
DECLARE
  v_emp   employees%ROWTYPE;
  v_msg   VARCHAR2(100);
  v_total NUMBER;
BEGIN
  SELECT * INTO v_emp FROM employees WHERE employee_id = 1;

  IF v_emp.commission_pct IS NOT NULL AND v_emp.salary > 80000 THEN
    v_msg := 'High-value manager with commission';
  ELSIF v_emp.commission_pct IS NOT NULL AND v_emp.salary <= 80000 THEN
    v_msg := 'Manager with commission, standard tier';
  ELSIF v_emp.commission_pct IS NULL AND v_emp.salary > 90000 THEN
    v_msg := 'Senior employee, consider adding a commission incentive';
  ELSE
    v_msg := 'Standard employee profile';
  END IF;

  -- NVL treats a missing commission as 0 so the arithmetic never yields NULL
  v_total := v_emp.salary + (v_emp.salary * NVL(v_emp.commission_pct, 0));

  DBMS_OUTPUT.PUT_LINE('Employee: ' || v_emp.first_name || ' ' || v_emp.last_name);
  DBMS_OUTPUT.PUT_LINE(v_msg);
  DBMS_OUTPUT.PUT_LINE('Total potential earnings: RWF ' || TO_CHAR(v_total, 'FM999,999,999.00'));
  EXCEPTION
  WHEN NO_DATA_FOUND THEN
    DBMS_OUTPUT.PUT_LINE('Employee_id 1 not found.');
END;
/

-- ===========================================
-- TASK C2: Course Availability Check (IF/ELSIF)
-- Student: Kavumbagu Nicolas | ID: 28289
-- ===========================================
-- Enrollment is counted with SQL, never typed in by hand.
DECLARE
  v_course   courses%ROWTYPE;
  v_enrolled NUMBER;
  v_status   VARCHAR2(60);
BEGIN
  SELECT * INTO v_course FROM courses WHERE course_id = 103;
  SELECT COUNT(*) INTO v_enrolled FROM enrollments WHERE course_id = 103;

  IF v_enrolled < v_course.max_students * 0.5 THEN
    v_status := 'Open, plenty of seats available';
  ELSIF v_enrolled <= v_course.max_students * 0.8 THEN      -- 50% to 80%
    v_status := 'Filling up, limited seats';
  ELSIF v_enrolled < v_course.max_students THEN            -- above 80%, not full
    v_status := 'Almost full, enroll soon';
  ELSE
    v_status := 'FULL, enrollment closed';
  END IF;

  DBMS_OUTPUT.PUT_LINE('Course:             ' || v_course.course_name);
  DBMS_OUTPUT.PUT_LINE('Maximum capacity:   ' || v_course.max_students);
  DBMS_OUTPUT.PUT_LINE('Current enrollment: ' || v_enrolled);
  DBMS_OUTPUT.PUT_LINE('Availability:       ' || v_status);
    EXCEPTION
  WHEN NO_DATA_FOUND THEN
    DBMS_OUTPUT.PUT_LINE('Course_id 103 not found.');
END;
/

-- ===========================================
-- TASK C3: Student Age Check
-- Student: Kavumbagu Nicolas | ID: 28289
-- ===========================================
DECLARE
  v_stu  students%ROWTYPE;
  v_age  NUMBER;
  v_year NUMBER;
BEGIN
  SELECT * INTO v_stu FROM students WHERE student_id = 1020;

  v_age  := TRUNC(MONTHS_BETWEEN(SYSDATE, v_stu.date_of_birth) / 12);
  v_year := EXTRACT(YEAR FROM v_stu.enrollment_date);

  DBMS_OUTPUT.PUT_LINE('Student: ' || v_stu.first_name || ' ' || v_stu.last_name);
  DBMS_OUTPUT.PUT_LINE('Age: ' || v_age);

  IF v_age < 18 THEN
    DBMS_OUTPUT.PUT_LINE('Minor student, parental consent required');
  ELSIF v_age <= 25 THEN
    DBMS_OUTPUT.PUT_LINE('Traditional student age');
  ELSE
    DBMS_OUTPUT.PUT_LINE('Mature student, eligible for the evening program');
  END IF;

  -- Separate IF: independent of the age classification above
  IF v_year = 2023 THEN
    DBMS_OUTPUT.PUT_LINE('First-year cohort (2023)');
  ELSE
    DBMS_OUTPUT.PUT_LINE('Joined in ' || v_year);
  END IF;
EXCEPTION
  WHEN NO_DATA_FOUND THEN
    DBMS_OUTPUT.PUT_LINE('Student 1020 not found.');
END;
/

-- ===========================================
-- TASK D1: Score to Grade Conversion (searched CASE statement)
-- Student: Kavumbagu Nicolas | ID: 28289
-- ===========================================
-- The NULL test comes first: comparing NULL with >= is never true,
-- so an ungraded score must be caught before the ranges are checked.
DECLARE
  v_score    enrollments.score%TYPE;
  v_stored   enrollments.grade%TYPE;
  v_computed VARCHAR2(20);
BEGIN
  SELECT score, grade INTO v_score, v_stored
  FROM   enrollments
  WHERE  enrollment_id = 400;

  CASE
    WHEN v_score IS NULL THEN v_computed := 'Not yet graded';
    WHEN v_score >= 90   THEN v_computed := 'A';
    WHEN v_score >= 80   THEN v_computed := 'B';
    WHEN v_score >= 70   THEN v_computed := 'C';
    WHEN v_score >= 60   THEN v_computed := 'D';
    ELSE                      v_computed := 'F';
  END CASE;

  DBMS_OUTPUT.PUT_LINE('Score: ' || NVL(TO_CHAR(v_score), 'NULL') ||
                       ' | Stored grade: ' || NVL(v_stored, 'NULL') ||
                       ' | Computed grade: ' || v_computed);

  IF v_computed = v_stored THEN
    DBMS_OUTPUT.PUT_LINE('Grade match: YES');
  ELSE
    DBMS_OUTPUT.PUT_LINE('Grade match: NO (stored ' || NVL(v_stored, 'NULL') ||
                         ', computed ' || v_computed || ')');
  END IF;
EXCEPTION
  WHEN NO_DATA_FOUND THEN
    DBMS_OUTPUT.PUT_LINE('Enrollment 5 not found.');
END;
/

-- ===========================================
-- TASK D2: Department Building Codes (simple CASE + CASE expression)
-- Student: Kavumbagu Nicolas | ID: 28289
-- ===========================================
DECLARE
  v_dept departments%ROWTYPE;
  v_code VARCHAR2(40);
BEGIN
  SELECT * INTO v_dept FROM departments WHERE department_name = 'Computer Science';

  -- Simple CASE: compares one selector (department_name) with fixed values
  CASE v_dept.department_name
    WHEN 'Computer Science' THEN v_code := 'BLD-CS | ICT Wing';
    WHEN 'Mathematics'      THEN v_code := 'BLD-MT | Science Wing';
    WHEN 'Business'         THEN v_code := 'BLD-BS | Commerce Wing';
    WHEN 'Engineering'      THEN v_code := 'BLD-EN | Technical Wing';
    WHEN 'Psychology'       THEN v_code := 'BLD-PS | Humanities Wing';
    ELSE                         v_code := 'BLD-GN | General Wing';
  END CASE;

  DBMS_OUTPUT.PUT_LINE('Department: ' || v_dept.department_name);
  DBMS_OUTPUT.PUT_LINE('Building code: ' || v_code);
  DBMS_OUTPUT.PUT_LINE('Budget: RWF ' || TO_CHAR(v_dept.budget, 'FM999,999,999'));

  -- CASE expression used directly inside PUT_LINE
  DBMS_OUTPUT.PUT_LINE('Budget status: ' ||
    CASE
      WHEN v_dept.budget > 600000  THEN 'Well Funded'
      WHEN v_dept.budget >= 400000 THEN 'Adequately Funded'
      ELSE                              'Underfunded'
    END);
EXCEPTION
  WHEN NO_DATA_FOUND THEN
    DBMS_OUTPUT.PUT_LINE('Computer Science department not found.');
END;
/

-- ===========================================
-- TASK D3: Job Title Rank (searched CASE with LIKE)
-- Student: Kavumbagu Nicolas | ID: 28289
-- ===========================================
-- WHEN branches are tested top to bottom; the first match wins, so the
-- exact professor titles come before the LIKE patterns.
DECLARE
  v_emp        employees%ROWTYPE;
  v_rank       NUMBER;
  v_rank_title VARCHAR2(30);
BEGIN
  SELECT * INTO v_emp FROM employees WHERE employee_id = 14;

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

  DBMS_OUTPUT.PUT_LINE('Employee:   ' || v_emp.first_name || ' ' || v_emp.last_name);
  DBMS_OUTPUT.PUT_LINE('Job title:  ' || v_emp.job_title);
  DBMS_OUTPUT.PUT_LINE('Rank:       ' || v_rank || ' (' || v_rank_title || ')');
  DBMS_OUTPUT.PUT_LINE('Salary:     RWF ' || TO_CHAR(v_emp.salary, 'FM999,999,999'));

  IF v_rank <= 2 AND v_emp.salary < 100000 THEN
    DBMS_OUTPUT.PUT_LINE('Promotion eligible');
  ELSE
    DBMS_OUTPUT.PUT_LINE('Not eligible for promotion yet');
  END IF;
EXCEPTION
  WHEN NO_DATA_FOUND THEN
    DBMS_OUTPUT.PUT_LINE('Employee 14 not found.');
END;
/

-- ===========================================
-- TASK E1: Basic LOOP - Tuition Fee Calculator
-- Student: Kavumbagu Nicolas | ID: 28289
-- ===========================================
-- Courses are added one by one in course_id order from 101 until the
-- running total reaches 15 credits. The loop also stops if the courses
-- run out, so it can never run past the last course_id.
DECLARE
  c_fee_per_credit CONSTANT NUMBER := 150000;
  v_course_id      courses.course_id%TYPE := 101;
  v_max_id         courses.course_id%TYPE;
  v_name           courses.course_name%TYPE;
  v_credits        courses.credits%TYPE;
  v_total_credits  NUMBER := 0;
  v_total_tuition  NUMBER := 0;
BEGIN
  SELECT MAX(course_id) INTO v_max_id FROM courses;

  LOOP
    SELECT course_name, credits INTO v_name, v_credits
    FROM   courses
    WHERE  course_id = v_course_id;

    v_total_credits := v_total_credits + v_credits;
    v_total_tuition := v_total_credits * c_fee_per_credit;

    DBMS_OUTPUT.PUT_LINE('Added: ' || v_name || ' (' || v_credits || ')' ||
        ' | Total: ' || v_total_credits || ' credits' ||
        ' | RWF ' || TO_CHAR(v_total_tuition, 'FM999,999,999'));

    EXIT WHEN v_total_credits >= 15 OR v_course_id >= v_max_id;
    v_course_id := v_course_id + 1;
  END LOOP;

  DBMS_OUTPUT.PUT_LINE('----------------------------------------');
  DBMS_OUTPUT.PUT_LINE('Final total credits: ' || v_total_credits);
  DBMS_OUTPUT.PUT_LINE('Final tuition: RWF ' || TO_CHAR(v_total_tuition, 'FM999,999,999'));
  DBMS_OUTPUT.PUT_LINE('Average cost per credit: RWF ' ||
        TO_CHAR(v_total_tuition / v_total_credits, 'FM999,999,999'));
EXCEPTION
  WHEN NO_DATA_FOUND THEN
    DBMS_OUTPUT.PUT_LINE('Course 101 not found.');
END;
/

-- ===========================================
-- TASK E2: WHILE Loop - Department Salary Report
-- Student: Kavumbagu Nicolas | ID: 28289
-- ===========================================
-- An explicit cursor returns the Computer Science employees. The WHILE
-- loop runs as long as the last FETCH found a row (%FOUND). The first
-- FETCH happens before the loop and the next one at the end of every pass.
DECLARE
  c_dept CONSTANT VARCHAR2(50) := 'Computer Science';

  CURSOR c_emp IS
    SELECT first_name, last_name, salary
    FROM   employees
    WHERE  department = c_dept
    ORDER BY employee_id;

  v_rec        c_emp%ROWTYPE;
  v_count      NUMBER := 0;
  v_total      NUMBER := 0;
  v_high       NUMBER := 0;    -- salary > 75,000
  v_low        NUMBER := 0;    -- salary < 65,000
  v_top_name   VARCHAR2(120);
  v_top_salary NUMBER := -1;
BEGIN
  OPEN c_emp;
  FETCH c_emp INTO v_rec;

  WHILE c_emp%FOUND LOOP
    v_count := v_count + 1;
    v_total := v_total + v_rec.salary;

    IF v_rec.salary > 75000 THEN v_high := v_high + 1; END IF;
    IF v_rec.salary < 65000 THEN v_low  := v_low  + 1; END IF;

    IF v_rec.salary > v_top_salary THEN      -- track the highest paid
      v_top_salary := v_rec.salary;
      v_top_name   := v_rec.first_name || ' ' || v_rec.last_name;
    END IF;

    FETCH c_emp INTO v_rec;
  END LOOP;
  CLOSE c_emp;

  DBMS_OUTPUT.PUT_LINE('===== ' || c_dept || ' Salary Report =====');
  DBMS_OUTPUT.PUT_LINE('Total Employees: ' || v_count);
  DBMS_OUTPUT.PUT_LINE('Total Salary Bill: RWF ' || TO_CHAR(v_total, 'FM999,999,999'));
  IF v_count > 0 THEN
    DBMS_OUTPUT.PUT_LINE('Average Salary: RWF ' || TO_CHAR(ROUND(v_total / v_count, 2), 'FM999,999,999.00'));
  END IF;
  DBMS_OUTPUT.PUT_LINE('High Earners (>75k): ' || v_high);
  DBMS_OUTPUT.PUT_LINE('Low Earners (<65k): ' || v_low);
  DBMS_OUTPUT.PUT_LINE('Highest Paid: ' || v_top_name || ' - RWF ' || TO_CHAR(v_top_salary, 'FM999,999,999'));
  DBMS_OUTPUT.PUT_LINE('==========================================');
END;
/

-- ===========================================
-- TASK E3: FOR Loop - Academic Performance Table
-- Student: Kavumbagu Nicolas | ID: 28289
-- ===========================================
-- The numeric FOR loop visits student IDs 1001..1010. Two CASE
-- statements give a performance label and a course-load label; one
-- counter per label is increased so a summary can be printed at the end.
DECLARE
  v_first   students.first_name%TYPE;
  v_last    students.last_name%TYPE;
  v_gpa     students.gpa%TYPE;
  v_enr     NUMBER;
  v_label   VARCHAR2(20);
  v_load    VARCHAR2(20);
  v_printed NUMBER := 0;
  v_summa   NUMBER := 0;
  v_magna   NUMBER := 0;
  v_cum     NUMBER := 0;
  v_satis   NUMBER := 0;
  v_prob    NUMBER := 0;
BEGIN
  FOR i IN 1001 .. 1010 LOOP
    SELECT first_name, last_name, gpa INTO v_first, v_last, v_gpa
    FROM   students
    WHERE  student_id = i;

    SELECT COUNT(*) INTO v_enr FROM enrollments WHERE student_id = i;

    CASE
      WHEN v_gpa >= 3.9 THEN v_label := 'Summa Cum Laude'; v_summa := v_summa + 1;
      WHEN v_gpa >= 3.7 THEN v_label := 'Magna Cum Laude'; v_magna := v_magna + 1;
      WHEN v_gpa >= 3.5 THEN v_label := 'Cum Laude';       v_cum   := v_cum   + 1;
      WHEN v_gpa >= 3.0 THEN v_label := 'Satisfactory';    v_satis := v_satis + 1;
      ELSE                   v_label := 'Probation';       v_prob  := v_prob  + 1;
    END CASE;

    CASE
      WHEN v_enr <= 1 THEN v_load := 'Under-enrolled';
      WHEN v_enr <= 3 THEN v_load := 'Normal Load';
      ELSE                 v_load := 'Full Load';
    END CASE;

    DBMS_OUTPUT.PUT_LINE('| ID:' || i || ' | ' || v_first || ' ' || v_last ||
                         ' | GPA:' || v_gpa || ' | ' || v_label || ' | ' || v_load || ' |');
    v_printed := v_printed + 1;
  END LOOP;

  DBMS_OUTPUT.PUT_LINE('----------------------------------------');
  DBMS_OUTPUT.PUT_LINE('Students printed: ' || v_printed);
  DBMS_OUTPUT.PUT_LINE('Summa Cum Laude: ' || v_summa);
  DBMS_OUTPUT.PUT_LINE('Magna Cum Laude: ' || v_magna);
  DBMS_OUTPUT.PUT_LINE('Cum Laude:       ' || v_cum);
  DBMS_OUTPUT.PUT_LINE('Satisfactory:    ' || v_satis);
  DBMS_OUTPUT.PUT_LINE('Probation:       ' || v_prob);
  EXCEPTION
  WHEN NO_DATA_FOUND THEN
    DBMS_OUTPUT.PUT_LINE('students from 1001 to 1010 not found.');
END;
/

-- ===========================================
-- TASK F1: Combined Challenge - Employee Profile Report
-- Student: Kavumbagu Nicolas | ID: 28289
-- ===========================================
-- Step 1: profile (%ROWTYPE, years of service, IF/ELSIF/ELSE)
-- Step 2: pay grade (CASE) and raise decision
-- Step 3: department summary (FOR loop)
-- Step 4: formatted report
--
-- Pay grade ranges (my own design, monthly salary in RWF):
--   Grade 1: below 50,000
--   Grade 2: 50,000 to 64,999
--   Grade 3: 65,000 to 79,999
--   Grade 4: 80,000 to 94,999
--   Grade 5: 95,000 and above
DECLARE
  v_emp          employees%ROWTYPE;
  v_years        NUMBER;
  v_status       VARCHAR2(20);
  v_grade        NUMBER;
  v_raise        VARCHAR2(30);
  v_proposed     NUMBER;            -- stays NULL when no raise is due
  v_colleagues   NUMBER := 0;
  v_max_salary   NUMBER := 0;
  v_earn_more    NUMBER := 0;
BEGIN
  -- ---------- Step 1: Profile ----------
  SELECT * INTO v_emp FROM employees WHERE employee_id = 5;
  v_years := MONTHS_BETWEEN(SYSDATE, v_emp.hire_date) / 12;

  IF v_years < 2 THEN
    v_status := 'Probationary';
  ELSIF v_years <= 5 THEN
    v_status := 'Confirmed';
  ELSE
    v_status := 'Senior Staff';
  END IF;

  -- ---------- Step 2: Salary analysis ----------
  CASE
    WHEN v_emp.salary < 50000 THEN v_grade := 1;
    WHEN v_emp.salary < 65000 THEN v_grade := 2;
    WHEN v_emp.salary < 80000 THEN v_grade := 3;
    WHEN v_emp.salary < 95000 THEN v_grade := 4;
    ELSE                           v_grade := 5;
  END CASE;

  IF v_years > 3 AND v_emp.salary < 85000 THEN
    v_raise    := 'Raise recommended';
    v_proposed := v_emp.salary * 1.10;
  ELSE
    v_raise    := 'No raise due';
  END IF;

  -- ---------- Step 3: Department summary ----------
  FOR r IN (SELECT employee_id, salary
            FROM   employees
            WHERE  department = v_emp.department) LOOP
    IF r.salary > v_max_salary THEN          -- highest salary in the department
      v_max_salary := r.salary;
    END IF;
    IF r.employee_id <> v_emp.employee_id THEN   -- colleagues exclude Tom
      v_colleagues := v_colleagues + 1;
      IF r.salary > v_emp.salary THEN
        v_earn_more := v_earn_more + 1;
      END IF;
    END IF;
  END LOOP;

  -- ---------- Step 4: Report ----------
  DBMS_OUTPUT.PUT_LINE('========================================');
  DBMS_OUTPUT.PUT_LINE('EMPLOYEE PROFILE REPORT');
  DBMS_OUTPUT.PUT_LINE('AUCA Staff Records System');
  DBMS_OUTPUT.PUT_LINE('========================================');
  DBMS_OUTPUT.PUT_LINE('Employee: ' || v_emp.first_name || ' ' || v_emp.last_name ||
                       ' (ID: ' || v_emp.employee_id || ')');
  DBMS_OUTPUT.PUT_LINE('Department: ' || v_emp.department);
  DBMS_OUTPUT.PUT_LINE('Job Title: ' || v_emp.job_title);
  DBMS_OUTPUT.PUT_LINE('Hire Date: ' ||
        UPPER(TO_CHAR(v_emp.hire_date, 'DD-MON-YY', 'NLS_DATE_LANGUAGE=ENGLISH')) ||
        ' | Years of Service: ' || TO_CHAR(v_years, 'FM990.0'));
  DBMS_OUTPUT.PUT_LINE('Service Status: ' || v_status);
  DBMS_OUTPUT.PUT_LINE('Salary: RWF ' || TO_CHAR(v_emp.salary, 'FM999,999') ||
                       ' | Pay Grade: ' || v_grade);
  DBMS_OUTPUT.PUT_LINE('Raise Status: ' || v_raise);
  DBMS_OUTPUT.PUT_LINE('Proposed Salary: ' ||
        CASE WHEN v_proposed IS NULL THEN 'N/A'
             ELSE 'RWF ' || TO_CHAR(v_proposed, 'FM999,999') END);
  DBMS_OUTPUT.PUT_LINE('Dept. Colleagues: ' || v_colleagues);
  DBMS_OUTPUT.PUT_LINE('Dept. Highest Salary: RWF ' || TO_CHAR(v_max_salary, 'FM999,999'));
  DBMS_OUTPUT.PUT_LINE('Colleagues Earning More: ' || v_earn_more);
  DBMS_OUTPUT.PUT_LINE('========================================');
EXCEPTION
  WHEN NO_DATA_FOUND THEN
    DBMS_OUTPUT.PUT_LINE('Employee 5 not found.');
END;
/

-- ===========================================
-- TASK G1: Plain SQL version of the E2 report
-- Student: Kavumbagu Nicolas | ID: 28289
-- ===========================================
-- One aggregate query returns every figure of the E2 report.
-- KEEP (DENSE_RANK FIRST ORDER BY salary DESC) picks the name from the
-- row with the highest salary without needing a subquery.
SELECT COUNT(*)                                        AS total_employees,
       SUM(salary)                                     AS total_salary_bill,
       ROUND(AVG(salary), 2)                           AS avg_salary,
       SUM(CASE WHEN salary > 75000 THEN 1 ELSE 0 END) AS high_earners,
       SUM(CASE WHEN salary < 65000 THEN 1 ELSE 0 END) AS low_earners,
       MAX(first_name || ' ' || last_name)
         KEEP (DENSE_RANK FIRST ORDER BY salary DESC)  AS highest_paid,
       MAX(salary)                                     AS highest_salary
FROM   employees
WHERE  department = 'Computer Science';