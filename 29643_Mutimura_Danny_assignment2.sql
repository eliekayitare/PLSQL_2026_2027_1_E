SET SERVEROUTPUT ON;

-- ===========================================
-- TASK A1(a): Department summary
-- Student: Mutimura Danny | ID: 29643
-- ===========================================
-- LEFT JOIN keeps departments with no employees (they show 0).
-- The course count is a correlated subquery, so it is not multiplied by the employee rows.
SELECT d.department_name, d.location, COUNT(e.employee_id) AS total_employees, NVL(SUM(e.salary), 0) AS total_salary_bill, ROUND(NVL(AVG(e.salary), 0), 2)     AS average_salary, (SELECT COUNT(*) FROM   courses c  WHERE  c.department = d.department_name) AS total_courses FROM   departments d LEFT JOIN employees e ON d.department_name = e.department GROUP BY d.department_name, d.location ORDER BY total_salary_bill DESC;

-- ===========================================
-- TASK A1(b): Departments over budget
-- Student:  Mutimura Danny | ID: 29643
-- ===========================================
-- GROUP BY gives one salary total per department.
-- HAVING filters after grouping, so only departments over budget remain.
SELECT d.department_name, d.budget, SUM(e.salary) AS total_salary_bill, SUM(e.salary) - d.budget AS amount_over_budget FROM   departments d JOIN   employees e ON d.department_name = e.department GROUP BY d.department_name, d.budget HAVING SUM(e.salary) > d.budget;

-- ===========================================
-- TASK B1: Variables and DBMS_OUTPUT
-- Student:  Mutimura Danny | ID: 29643
-- ===========================================
DECLARE
  v_course_name VARCHAR2(100) := 'Database Management Systems';
  v_credits     NUMBER(1)     := 4;
  v_start_date  DATE          := DATE '2024-09-01';
  v_is_heavy    BOOLEAN;
  v_heavy_text  VARCHAR2(5);
BEGIN
  -- Heavy course when credits are 3 or more
  v_is_heavy := (v_credits >= 3);

  -- DBMS_OUTPUT cannot print a BOOLEAN, so convert it to text first
  IF v_is_heavy THEN
    v_heavy_text := 'TRUE';
  ELSE
    v_heavy_text := 'FALSE';
  END IF;

  DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_name);
  DBMS_OUTPUT.PUT_LINE('Credits: ' || v_credits);
  DBMS_OUTPUT.PUT_LINE('Semester Start: ' || TO_CHAR(v_start_date, 'DD-MON-YY'));
  DBMS_OUTPUT.PUT_LINE('Heavy Course: ' || v_heavy_text);
END;
/

-- ===========================================
-- TASK B2: SELECT INTO with %TYPE
-- Student:  Mutimura Danny | ID: 29643
-- ===========================================
DECLARE
  -- %TYPE copies each column's data type from COURSES
  v_course_name courses.course_name%TYPE;
  v_instructor  courses.instructor%TYPE;
  v_credits     courses.credits%TYPE;
  v_max_stud    courses.max_students%TYPE;
BEGIN
  SELECT course_name, instructor, credits, max_students
  INTO   v_course_name, v_instructor, v_credits, v_max_stud
  FROM   courses
  WHERE  course_id = 110;

  DBMS_OUTPUT.PUT_LINE('Course Name: ' || v_course_name);
  DBMS_OUTPUT.PUT_LINE('Instructor: ' || v_instructor);
  DBMS_OUTPUT.PUT_LINE('Credits: ' || v_credits);
  DBMS_OUTPUT.PUT_LINE('Max Students: ' || v_max_stud);

  -- Warn when the course has 25 or fewer seats
  IF v_max_stud <= 25 THEN
    DBMS_OUTPUT.PUT_LINE('Limited seats available!');
  END IF;
END;
/

-- ===========================================
-- TASK B3: %ROWTYPE
-- Student: Mutimura Danny | ID: 29643
-- ===========================================
DECLARE
  -- %ROWTYPE holds the whole employee row
  v_emp          employees%ROWTYPE;
  v_hire_year    NUMBER;
  v_years_worked NUMBER;
BEGIN
  SELECT * INTO v_emp
  FROM   employees
  WHERE  employee_id = 22;

  v_hire_year    := EXTRACT(YEAR FROM v_emp.hire_date);
  -- TRUNC keeps only complete years
  v_years_worked := TRUNC(MONTHS_BETWEEN(SYSDATE, v_emp.hire_date) / 12);

  DBMS_OUTPUT.PUT_LINE('Full Name: ' || v_emp.first_name || ' ' || v_emp.last_name);
  DBMS_OUTPUT.PUT_LINE('Department: ' || v_emp.department);
  DBMS_OUTPUT.PUT_LINE('Salary: ' || v_emp.salary);
  DBMS_OUTPUT.PUT_LINE('Hire Year: ' || v_hire_year);
  DBMS_OUTPUT.PUT_LINE('Complete Years Worked: ' || v_years_worked);
END;
/

-- ===========================================
-- TASK C1: Employee Commission Checker
-- Student:  Mutimura Danny | ID: 29643
-- ===========================================
DECLARE
  v_salary     employees.salary%TYPE;
  v_comm       employees.commission_pct%TYPE;
  v_total_earn NUMBER;
BEGIN
  SELECT salary, commission_pct
  INTO   v_salary, v_comm
  FROM   employees
  WHERE  employee_id = 1;

  -- Exactly one message prints, depending on commission and salary
  IF v_comm IS NOT NULL AND v_salary > 80000 THEN
    DBMS_OUTPUT.PUT_LINE('High-value manager with commission');
  ELSIF v_comm IS NOT NULL AND v_salary <= 80000 THEN
    DBMS_OUTPUT.PUT_LINE('Manager with commission, standard tier');
  ELSIF v_comm IS NULL AND v_salary > 90000 THEN
    DBMS_OUTPUT.PUT_LINE('Senior employee, consider adding a commission incentive');
  ELSE
    DBMS_OUTPUT.PUT_LINE('Standard employee profile');
  END IF;

  -- NVL treats a missing commission as 0
  v_total_earn := v_salary + (v_salary * NVL(v_comm, 0));
  DBMS_OUTPUT.PUT_LINE('Total Potential Earnings: ' || v_total_earn);
END;
/

-- ===========================================
-- TASK C2: Course Availability Check
-- Student:  Mutimura Danny | ID: 29643
-- ===========================================
DECLARE
  v_course_name courses.course_name%TYPE;
  v_max_stud    courses.max_students%TYPE;
  v_enrolled    NUMBER;
  v_status      VARCHAR2(50);
BEGIN
  SELECT course_name, max_students
  INTO   v_course_name, v_max_stud
  FROM   courses
  WHERE  course_id = 103;

  -- Count the students enrolled in the course
  SELECT COUNT(*)
  INTO   v_enrolled
  FROM   enrollments
  WHERE  course_id = 103;

  -- Availability depends on how full the course is
  IF v_enrolled < (v_max_stud * 0.5) THEN
    v_status := 'Open, plenty of seats available';
  ELSIF v_enrolled BETWEEN (v_max_stud * 0.5) AND (v_max_stud * 0.8) THEN
    v_status := 'Filling up, limited seats';
  ELSIF v_enrolled > (v_max_stud * 0.8) AND v_enrolled < v_max_stud THEN
    v_status := 'Almost full, enroll soon';
  ELSE
    v_status := 'FULL, enrollment closed';
  END IF;

  DBMS_OUTPUT.PUT_LINE('Course Name: ' || v_course_name);
  DBMS_OUTPUT.PUT_LINE('Max Capacity: ' || v_max_stud);
  DBMS_OUTPUT.PUT_LINE('Current Enrollment: ' || v_enrolled);
  DBMS_OUTPUT.PUT_LINE('Availability Status: ' || v_status);
END;
/

-- ===========================================
-- TASK C3: Student Age Check
-- Student:  Mutimura Danny | ID: 29643
-- ===========================================
DECLARE
  v_student students%ROWTYPE;
  v_age     NUMBER(3);
  v_year    NUMBER(4);
BEGIN
  SELECT * INTO v_student
  FROM   students
  WHERE  student_id = 1020;

  -- Age in whole years
  v_age  := TRUNC(MONTHS_BETWEEN(SYSDATE, v_student.date_of_birth) / 12);
  v_year := EXTRACT(YEAR FROM v_student.enrollment_date);

  DBMS_OUTPUT.PUT_LINE('Student: ' || v_student.first_name || ' ' || v_student.last_name);
  DBMS_OUTPUT.PUT_LINE('Age: ' || v_age);

  -- First IF: age category
  IF v_age < 18 THEN
    DBMS_OUTPUT.PUT_LINE('Minor student, parental consent required');
  ELSIF v_age <= 25 THEN
    DBMS_OUTPUT.PUT_LINE('Traditional student age');
  ELSE
    DBMS_OUTPUT.PUT_LINE('Mature student, eligible for the evening program');
  END IF;

  -- Separate IF: enrollment cohort note
  IF v_year = 2023 THEN
    DBMS_OUTPUT.PUT_LINE('First-year cohort (2023)');
  ELSE
    DBMS_OUTPUT.PUT_LINE('Joined in ' || v_year);
  END IF;
END;
/

-- ===========================================
-- TASK D1: Score to Grade Conversion
-- Student:  Mutimura Danny | ID: 29643
-- ===========================================
DECLARE
  v_score    enrollments.score%TYPE;
  v_stored   enrollments.grade%TYPE;
  v_computed VARCHAR2(20);
BEGIN
  SELECT score, grade
  INTO   v_score, v_stored
  FROM   enrollments
  WHERE  enrollment_id = 5;

  -- Searched CASE; the NULL check is first so a NULL score is not graded as F
  CASE
    WHEN v_score IS NULL THEN v_computed := 'Not yet graded';
    WHEN v_score >= 90   THEN v_computed := 'A';
    WHEN v_score >= 80   THEN v_computed := 'B';
    WHEN v_score >= 70   THEN v_computed := 'C';
    WHEN v_score >= 60   THEN v_computed := 'D';
    ELSE                      v_computed := 'F';
  END CASE;

  DBMS_OUTPUT.PUT_LINE('Score: ' || NVL(TO_CHAR(v_score), 'NULL'));
  DBMS_OUTPUT.PUT_LINE('Stored Grade: ' || NVL(v_stored, 'NULL'));
  DBMS_OUTPUT.PUT_LINE('Computed Grade: ' || v_computed);

  -- Compare the computed grade with the stored grade
  IF v_stored = v_computed THEN
    DBMS_OUTPUT.PUT_LINE('Grade match: YES');
  ELSE
    DBMS_OUTPUT.PUT_LINE('Grade match: NO (stored ' || NVL(v_stored, 'NULL') ||
                         ', computed ' || v_computed || ')');
  END IF;
END;
/

-- ===========================================
-- TASK D2: Department Building Codes
-- Student:  Mutimura Danny | ID: 29643
-- ===========================================
DECLARE
  v_dept     departments%ROWTYPE;
  v_building VARCHAR2(50);
  v_status   VARCHAR2(30);
BEGIN
  SELECT * INTO v_dept
  FROM   departments
  WHERE  department_name = 'Computer Science';

  -- Simple CASE on department_name for the building code
  CASE v_dept.department_name
    WHEN 'Computer Science' THEN v_building := 'BLD-CS | ICT Wing';
    WHEN 'Mathematics'      THEN v_building := 'BLD-MT | Science Wing';
    WHEN 'Business'         THEN v_building := 'BLD-BS | Commerce Wing';
    WHEN 'Engineering'      THEN v_building := 'BLD-EN | Technical Wing';
    WHEN 'Psychology'       THEN v_building := 'BLD-PS | Humanities Wing';
    ELSE                         v_building := 'BLD-GN | General Wing';
  END CASE;

  -- CASE expression inside the assignment for the budget status
  v_status := CASE
                WHEN v_dept.budget > 600000  THEN 'Well Funded'
                WHEN v_dept.budget >= 400000 THEN 'Adequately Funded'
                ELSE 'Underfunded'
              END;

  DBMS_OUTPUT.PUT_LINE('Department: ' || v_dept.department_name);
  DBMS_OUTPUT.PUT_LINE('Building: ' || v_building);
  DBMS_OUTPUT.PUT_LINE('Budget: RWF ' || TO_CHAR(v_dept.budget, '999,999,999'));
  DBMS_OUTPUT.PUT_LINE('Budget Status: ' || v_status);
END;
/

-- ===========================================
-- TASK D3: Job Title Rank
-- Student:  Mutimura Danny | ID: 29643
-- ===========================================
DECLARE
  v_emp        employees%ROWTYPE;
  v_rank_no    NUMBER(1);
  v_rank_title VARCHAR2(30);
BEGIN
  SELECT * INTO v_emp
  FROM   employees
  WHERE  employee_id = 14;

  -- Searched CASE on job_title; exact titles first, then LIKE patterns
  CASE
    WHEN v_emp.job_title = 'Full Professor' THEN
      v_rank_no := 1; v_rank_title := 'Senior Academic';
    WHEN v_emp.job_title = 'Associate Professor' THEN
      v_rank_no := 2; v_rank_title := 'Mid Academic';
    WHEN v_emp.job_title = 'Assistant Professor' THEN
      v_rank_no := 3; v_rank_title := 'Junior Academic';
    WHEN UPPER(v_emp.job_title) LIKE '%DEVELOPER%'
      OR UPPER(v_emp.job_title) LIKE '%ENGINEER%' THEN
      v_rank_no := 4; v_rank_title := 'Technical Staff';
    WHEN UPPER(v_emp.job_title) LIKE '%ADMIN%'
      OR UPPER(v_emp.job_title) LIKE '%COORDINATOR%' THEN
      v_rank_no := 5; v_rank_title := 'Administrative Staff';
    ELSE
      v_rank_no := 6; v_rank_title := 'General Staff';
  END CASE;

  DBMS_OUTPUT.PUT_LINE('Employee: ' || v_emp.first_name || ' ' || v_emp.last_name);
  DBMS_OUTPUT.PUT_LINE('Job Title: ' || v_emp.job_title);
  DBMS_OUTPUT.PUT_LINE('Rank: ' || v_rank_no || ' (' || v_rank_title || ')');
  DBMS_OUTPUT.PUT_LINE('Salary: RWF ' || TO_CHAR(v_emp.salary, '999,999'));

  -- Rank 2 or better means a rank number of 2 or lower
  IF v_rank_no <= 2 AND v_emp.salary < 100000 THEN
    DBMS_OUTPUT.PUT_LINE('Promotion eligible');
  ELSE
    DBMS_OUTPUT.PUT_LINE('Not eligible for promotion yet');
  END IF;
END;
/

-- ===========================================
-- TASK E1: Basic LOOP - Tuition Fee Calculator
-- Student: Mutimura Danny | ID: 29643
-- ===========================================
DECLARE
  c_fee_per_credit CONSTANT NUMBER := 150000;
  v_course_id      courses.course_id%TYPE := 101;
  v_name           courses.course_name%TYPE;
  v_credits        courses.credits%TYPE;
  v_total_credits  NUMBER := 0;
  v_total_tuition  NUMBER := 0;
BEGIN
  LOOP
    -- Fetch the next course in course_id order
    SELECT course_name, credits
    INTO   v_name, v_credits
    FROM   courses
    WHERE  course_id = v_course_id;

    -- Update the running totals
    v_total_credits := v_total_credits + v_credits;
    v_total_tuition := v_total_tuition + (v_credits * c_fee_per_credit);

    DBMS_OUTPUT.PUT_LINE('Added: ' || v_name || ' (' || v_credits || ') | Total: ' ||
                         v_total_credits || ' credits | RWF ' ||
                         TO_CHAR(v_total_tuition, 'FM999,999,999'));

    -- Exit after printing, so the last course is still shown
    EXIT WHEN v_total_credits >= 15;

    v_course_id := v_course_id + 1;
  END LOOP;

  DBMS_OUTPUT.PUT_LINE('----------------------------------------');
  DBMS_OUTPUT.PUT_LINE('Final Total Credits: ' || v_total_credits);
  DBMS_OUTPUT.PUT_LINE('Final Total Tuition: RWF ' || TO_CHAR(v_total_tuition, 'FM999,999,999'));
  DBMS_OUTPUT.PUT_LINE('Average Cost per Credit: RWF ' ||
                       TO_CHAR(v_total_tuition / v_total_credits, 'FM999,999,999'));
END;
/

-- ===========================================
-- TASK E2: WHILE Loop - Department Salary Report
-- Student: Mutimura Danny | ID: 29643
-- ===========================================
DECLARE
  -- Explicit cursor over the Computer Science employees
  CURSOR c_cs IS
    SELECT first_name, last_name, salary
    FROM   employees
    WHERE  department = 'Computer Science';

  v_rec          c_cs%ROWTYPE;
  v_count        NUMBER := 0;
  v_total_salary NUMBER := 0;
  v_high         NUMBER := 0;
  v_low          NUMBER := 0;
  v_top_salary   employees.salary%TYPE := 0;
  v_top_name     VARCHAR2(100);
BEGIN
  OPEN c_cs;
  FETCH c_cs INTO v_rec;   -- first fetch before the loop

  -- Loop while the last fetch found a row
  WHILE c_cs%FOUND LOOP
    v_count        := v_count + 1;
    v_total_salary := v_total_salary + v_rec.salary;

    IF v_rec.salary > 75000 THEN
      v_high := v_high + 1;
    END IF;

    IF v_rec.salary < 65000 THEN
      v_low := v_low + 1;
    END IF;

    -- Track the highest-paid employee
    IF v_rec.salary > v_top_salary THEN
      v_top_salary := v_rec.salary;
      v_top_name   := v_rec.first_name || ' ' || v_rec.last_name;
    END IF;

    FETCH c_cs INTO v_rec;   -- fetch the next row
  END LOOP;

  CLOSE c_cs;

  DBMS_OUTPUT.PUT_LINE('===== Computer Science Salary Report =====');
  DBMS_OUTPUT.PUT_LINE('Total Employees: ' || v_count);
  DBMS_OUTPUT.PUT_LINE('Total Salary Bill: RWF ' || TO_CHAR(v_total_salary, 'FM999,999,999'));
  IF v_count > 0 THEN
    DBMS_OUTPUT.PUT_LINE('Average Salary: RWF ' || TO_CHAR(ROUND(v_total_salary / v_count, 2), 'FM999,999,990.00'));
  ELSE
    DBMS_OUTPUT.PUT_LINE('Average Salary: RWF 0');
  END IF;
  DBMS_OUTPUT.PUT_LINE('High Earners (>75k): ' || v_high);
  DBMS_OUTPUT.PUT_LINE('Low Earners (<65k): ' || v_low);
  DBMS_OUTPUT.PUT_LINE('Highest Paid: ' || v_top_name || ' - RWF ' || TO_CHAR(v_top_salary, 'FM999,999,999'));
  DBMS_OUTPUT.PUT_LINE('==========================================');
END;
/

-- ===========================================
-- TASK E3: FOR Loop - Academic Performance Table
-- Student: Mutimura Danny | ID: 29643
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
  -- Numeric FOR loop over student IDs 1001 to 1010
  FOR i IN 1001..1010 LOOP
    SELECT first_name, last_name, gpa
    INTO   v_first, v_last, v_gpa
    FROM   students
    WHERE  student_id = i;

    -- Number of enrollments for this student
    SELECT COUNT(*)
    INTO   v_enrolled
    FROM   enrollments
    WHERE  student_id = i;

    -- First CASE: performance label from GPA
    v_label := CASE
                 WHEN v_gpa >= 3.9 THEN 'Summa Cum Laude'
                 WHEN v_gpa >= 3.7 THEN 'Magna Cum Laude'
                 WHEN v_gpa >= 3.5 THEN 'Cum Laude'
                 WHEN v_gpa >= 3.0 THEN 'Satisfactory'
                 ELSE 'Probation'
               END;

    -- Second CASE: course load from number of enrollments
    v_load := CASE
                WHEN v_enrolled <= 1 THEN 'Under-enrolled'
                WHEN v_enrolled <= 3 THEN 'Normal Load'
                ELSE 'Full Load'
              END;

    -- Count students per performance label
    CASE v_label
      WHEN 'Summa Cum Laude' THEN v_summa := v_summa + 1;
      WHEN 'Magna Cum Laude' THEN v_magna := v_magna + 1;
      WHEN 'Cum Laude'       THEN v_cum   := v_cum + 1;
      WHEN 'Satisfactory'    THEN v_satis := v_satis + 1;
      ELSE                        v_prob  := v_prob + 1;
    END CASE;

    v_printed := v_printed + 1;

    DBMS_OUTPUT.PUT_LINE('ID:' || i || ' | ' || v_first || ' ' || v_last ||
                         ' | GPA:' || v_gpa || ' | ' || v_label || ' | ' || v_load);
  END LOOP;

  DBMS_OUTPUT.PUT_LINE('----------------------------------------');
  DBMS_OUTPUT.PUT_LINE('Students printed: ' || v_printed);
  DBMS_OUTPUT.PUT_LINE('Summa Cum Laude: ' || v_summa);
  DBMS_OUTPUT.PUT_LINE('Magna Cum Laude: ' || v_magna);
  DBMS_OUTPUT.PUT_LINE('Cum Laude: ' || v_cum);
  DBMS_OUTPUT.PUT_LINE('Satisfactory: ' || v_satis);
  DBMS_OUTPUT.PUT_LINE('Probation: ' || v_prob);
END;
/

-- ===========================================
-- TASK F1: Combined Challenge - Employee Profile Report
-- Student: Mutimura Danny | ID: 29643
-- ===========================================
DECLARE
  v_emp          employees%ROWTYPE;
  v_years        NUMBER;
  v_status       VARCHAR2(20);
  v_grade        NUMBER(1);
  v_raise_status VARCHAR2(30);
  v_proposed     VARCHAR2(20);
  v_colleagues   NUMBER := 0;
  v_dept_high    NUMBER := 0;
  v_earn_more    NUMBER := 0;
BEGIN
  -- Step 1: Profile (fetch the row, work out years of service, classify the service)
  SELECT * INTO v_emp
  FROM   employees
  WHERE  employee_id = 5;

  v_years := MONTHS_BETWEEN(SYSDATE, v_emp.hire_date) / 12;

  IF v_years < 2 THEN
    v_status := 'Probationary';
  ELSIF v_years <= 5 THEN
    v_status := 'Confirmed';
  ELSE
    v_status := 'Senior Staff';
  END IF;

  -- Step 2: Salary Analysis
  -- Pay grade ranges (my design):
  --   Grade 1: below 50,000
  --   Grade 2: 50,000 to 64,999
  --   Grade 3: 65,000 to 79,999
  --   Grade 4: 80,000 to 94,999
  --   Grade 5: 95,000 and above
  v_grade := CASE
               WHEN v_emp.salary < 50000 THEN 1
               WHEN v_emp.salary < 65000 THEN 2
               WHEN v_emp.salary < 80000 THEN 3
               WHEN v_emp.salary < 95000 THEN 4
               ELSE 5
             END;

  -- Raise rule: more than 3 years of service and salary below 85,000
  IF v_years > 3 AND v_emp.salary < 85000 THEN
    v_raise_status := 'Raise recommended';
    v_proposed     := TO_CHAR(v_emp.salary * 1.10, 'FM999,999');
  ELSE
    v_raise_status := 'No raise due';
    v_proposed     := 'N/A';
  END IF;

  -- Step 3: Department Summary (FOR loop over all employees in Tom's department)
  FOR r IN (SELECT employee_id, salary
            FROM   employees
            WHERE  department = v_emp.department) LOOP
    -- Highest salary in the department (includes Tom)
    IF r.salary > v_dept_high THEN
      v_dept_high := r.salary;
    END IF;

    -- Colleagues exclude Tom himself
    IF r.employee_id <> v_emp.employee_id THEN
      v_colleagues := v_colleagues + 1;
      IF r.salary > v_emp.salary THEN
        v_earn_more := v_earn_more + 1;
      END IF;
    END IF;
  END LOOP;

  -- Step 4: Report
  DBMS_OUTPUT.PUT_LINE('========================================');
  DBMS_OUTPUT.PUT_LINE(' EMPLOYEE PROFILE REPORT');
  DBMS_OUTPUT.PUT_LINE(' AUCA Staff Records System');
  DBMS_OUTPUT.PUT_LINE('========================================');
  DBMS_OUTPUT.PUT_LINE('Employee: ' || v_emp.first_name || ' ' || v_emp.last_name ||
                       ' (ID: ' || v_emp.employee_id || ')');
  DBMS_OUTPUT.PUT_LINE('Department: ' || v_emp.department);
  DBMS_OUTPUT.PUT_LINE('Job Title: ' || v_emp.job_title);
  DBMS_OUTPUT.PUT_LINE('Hire Date: ' || TO_CHAR(v_emp.hire_date, 'DD-MON-YY') ||
                       ' | Years of Service: ' || TO_CHAR(v_years, 'FM990.0'));
  DBMS_OUTPUT.PUT_LINE('Service Status: ' || v_status);
  DBMS_OUTPUT.PUT_LINE('----------------------------------------');
  DBMS_OUTPUT.PUT_LINE('Salary: RWF ' || TO_CHAR(v_emp.salary, 'FM999,999') ||
                       ' | Pay Grade: ' || v_grade);
  DBMS_OUTPUT.PUT_LINE('Raise Status: ' || v_raise_status);
  DBMS_OUTPUT.PUT_LINE('Proposed Salary: RWF ' || v_proposed);
  DBMS_OUTPUT.PUT_LINE('----------------------------------------');
  DBMS_OUTPUT.PUT_LINE('Dept. Colleagues: ' || v_colleagues);
  DBMS_OUTPUT.PUT_LINE('Dept. Highest Salary: RWF ' || TO_CHAR(v_dept_high, 'FM999,999'));
  DBMS_OUTPUT.PUT_LINE('Colleagues Earning More: ' || v_earn_more);
  DBMS_OUTPUT.PUT_LINE('========================================');
END;
/

-- ===========================================
-- TASK G1: Plain SQL version of the E2 report
-- Student: Mutimura Danny | ID: 29643
-- ===========================================
-- One SELECT: aggregates and conditional counts replace the loop.
-- KEEP (DENSE_RANK LAST ...) returns the name of the highest-paid employee.
SELECT COUNT(*)                                        AS total_employees,
       SUM(salary)                                     AS total_salary_bill,
       ROUND(AVG(salary), 2)                           AS average_salary,
       SUM(CASE WHEN salary > 75000 THEN 1 ELSE 0 END) AS high_earners,
       SUM(CASE WHEN salary < 65000 THEN 1 ELSE 0 END) AS low_earners,
       MAX(first_name || ' ' || last_name)
         KEEP (DENSE_RANK LAST ORDER BY salary)        AS highest_paid_name,
       MAX(salary)                                     AS highest_salary
FROM   employees
WHERE  department = 'Computer Science';