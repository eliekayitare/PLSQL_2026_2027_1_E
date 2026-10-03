-- ===========================================
-- TASK A1(a): Department summary
-- Student:keza uluat kendra| ID:29083
-- ===========================================
-- LEFT JOIN keeps departments with no employees (shown as 0).
-- The course count is a correlated subquery so it is not multiplied by the employee rows.
SELECT d.department_name, d.location,
     COUNT(e.employee_id)  AS num_employees,
       NVL(SUM(e.salary), 0)    AS total_salary_bill,
      NVL(ROUND(AVG(e.salary), 2), 0)   AS avg_salary,
       (SELECT COUNT(*)
          FROM courses c
         WHERE c.department = d.department_name) AS num_courses
FROM   departments d
LEFT JOIN employees e ON e.department = d.department_name
GROUP BY d.department_name, d.location
ORDER BY total_salary_bill DESC;


-- ===========================================
-- TASK A1(b): Departments over budget
-- Student:keza uluat kendra| ID:29083
-- ===========================================
-- HAVING filters after grouping, which WHERE cannot do with aggregates.
SELECT d.department_name,  d.budget,
       SUM(e.salary) AS total_salary_bill,
       SUM(e.salary) - d.budget AS amount_over_budget
FROM   departments d
JOIN   employees e ON e.department = d.department_name
GROUP BY d.department_name, d.budget
HAVING SUM(e.salary) > d.budget;

-- ===========================================
-- TASK B1: Variables and DBMS_OUTPUT
-- Student:keza uluat kendra| ID:29083
-- ===========================================
SET SERVEROUTPUT ON
DECLARE
  -- name of a course that exists in the COURSES table
  v_course_name    VARCHAR2(100) := 'Database Management Systems';
  -- credits must be between 1 and 5, so NUMBER(1) is enough
  v_credits        NUMBER(1)     := 4;
  -- DATE literal: always in the fixed YYYY-MM-DD format
  v_semester_start DATE          := DATE '2024-09-01';
  -- BOOLEAN can be TRUE/FALSE/NULL, but DBMS_OUTPUT cannot print it directly
  v_heavy          BOOLEAN;
BEGIN
  -- a course with 3 or more credits counts as "heavy"
  v_heavy := (v_credits >= 3);

  DBMS_OUTPUT.PUT_LINE('Course: '         || v_course_name);
  DBMS_OUTPUT.PUT_LINE('Credits: '        || v_credits);
  -- TO_CHAR formats the date as 01-SEP-24, matching the sample output
  DBMS_OUTPUT.PUT_LINE('Semester Start: ' || TO_CHAR(v_semester_start, 'DD-MON-YY'));
  -- CASE expression converts the BOOLEAN to text so it can be printed
  DBMS_OUTPUT.PUT_LINE('Heavy Course: '   || CASE WHEN v_heavy THEN 'TRUE' ELSE 'FALSE' END);
END;
/

-- ===========================================
-- TASK B2: SELECT INTO with %TYPE
-- Student:keza uluat kendra| ID:29083
-- ===========================================
DECLARE
  -- %TYPE copies each column's data type, so the variables always match the table
  v_name     courses.course_name%TYPE;
  v_instr    courses.instructor%TYPE;
  v_credits  courses.credits%TYPE;
  v_max      courses.max_students%TYPE;
BEGIN
  -- SELECT INTO must return exactly one row; course_id is unique so it does
  SELECT course_name, instructor, credits, max_students
    INTO v_name, v_instr, v_credits, v_max
    FROM courses
   WHERE course_id = 110;

  DBMS_OUTPUT.PUT_LINE('Course: '       || v_name);
  DBMS_OUTPUT.PUT_LINE('Instructor: '   || v_instr);
  DBMS_OUTPUT.PUT_LINE('Credits: '      || v_credits);
  DBMS_OUTPUT.PUT_LINE('Max Students: ' || v_max);

  -- 25 or fewer seats counts as limited, so the test is <= (not <)
  IF v_max <= 25 THEN
    DBMS_OUTPUT.PUT_LINE('Limited seats available!');
  END IF;
END;
/

-- ===========================================
-- TASK B3: %ROWTYPE
-- Student:keza uluat kendra| ID:29083
-- ===========================================
DECLARE
   v_emp   employees%ROWTYPE;  -- holds the whole row
  v_years NUMBER;
 BEGIN
   SELECT * INTO v_emp FROM employees WHERE employee_id = 22;

  --complete years = whole years between hire_date and today
    v_years := TRUNC(MONTHS_BETWEEN(SYSDATE, v_emp.hire_date) / 12);

 DBMS_OUTPUT.PUT_LINE('Name: '       || v_emp.first_name || ' ' || v_emp.last_name);
  DBMS_OUTPUT.PUT_LINE('Department: ' || v_emp.department);
DBMS_OUTPUT.PUT_LINE('Salary: RWF ' || TRIM(TO_CHAR(v_emp.salary, '999,999')));
 DBMS_OUTPUT.PUT_LINE('Hire Year: '  || EXTRACT(YEAR FROM v_emp.hire_date));
  DBMS_OUTPUT.PUT_LINE('Years of service: ' || v_years);
  END;
/

-- ===========================================
-- TASK C1: Employee Commission Checker
-- Student:keza uluat kendra| ID:29083
-- ===========================================
 SET SERVEROUTPUT ON
 DECLARE
  v_emp   employees%ROWTYPE;   -- full row for employee 1
  v_total NUMBER;              -- salary + commission
 BEGIN
  SELECT * INTO v_emp FROM employees WHERE employee_id = 1;
   DBMS_OUTPUT.PUT_LINE('Employee: ' || v_emp.first_name || ' ' || v_emp.last_name);
   --Exactly one branch runs. The 2nd branch already implies salary <= 80,000
  -- because the 1st branch caught everything above it.
 IF v_emp.commission_pct IS NOT NULL AND v_emp.salary > 80000 THEN
    DBMS_OUTPUT.PUT_LINE('High-value manager with commission');
  ELSIF v_emp.commission_pct IS NOT NULL THEN
    DBMS_OUTPUT.PUT_LINE('Manager with commission, standard tier');
 ELSIF v_emp.salary > 90000 THEN
    DBMS_OUTPUT.PUT_LINE('Senior employee, consider adding a commission incentive');
  ELSE
 DBMS_OUTPUT.PUT_LINE('Standard employee profile');
  END IF;
  -- NVL turns a NULL commission into 0 so the arithmetic does not return NULL
  v_total := v_emp.salary + (v_emp.salary * NVL(v_emp.commission_pct, 0));
   DBMS_OUTPUT.PUT_LINE('Total potential earnings: RWF ' || TRIM(TO_CHAR(v_total, '999,999.99')));
 END;
/

-- ===========================================
-- TASK C2: Course Availability Check
-- Student:keza uluat kendra| ID:29083
-- ===========================================
DECLARE
   v_name     courses.course_name%TYPE;
  v_max      courses.max_students%TYPE;
  v_enrolled NUMBER;
  v_status   VARCHAR2(50);
 BEGIN
  SELECT course_name, max_students
    INTO v_name, v_max
    FROM courses
   WHERE course_id = 103;

  -- count enrollments for this course (derived, not hardcoded)
  SELECT COUNT(*) INTO v_enrolled
    FROM enrollments
   WHERE course_id = 103;

  -- Order matters: lowest threshold first. Exactly 80% falls in "Filling up"
  -- because the task says "between 50% and 80%" (inclusive).
 IF v_enrolled < v_max * 0.5 THEN
    v_status := 'Open, plenty of seats available';
  ELSIF v_enrolled <= v_max * 0.8 THEN
    v_status := 'Filling up, limited seats';
 ELSIF v_enrolled < v_max THEN
    v_status := 'Almost full, enroll soon';
  ELSE
    v_status := 'FULL, enrollment closed';
  END IF;
  DBMS_OUTPUT.PUT_LINE('Course: '           || v_name);
  DBMS_OUTPUT.PUT_LINE('Maximum Capacity: ' || v_max);
  DBMS_OUTPUT.PUT_LINE('Current Enrollment: ' || v_enrolled);
  DBMS_OUTPUT.PUT_LINE('Status: '           || v_status);
END;
/

-- ===========================================
-- TASK C3: Student Age Check
-- Student:keza uluat kendra| ID:29083
-- ===========================================
 DECLARE
  v_stu students%ROWTYPE;
  v_age NUMBER;
  BEGIN
  SELECT * INTO v_stu FROM students WHERE student_id = 1020;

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

  -- Separate IF (not part of the chain above), as the task requires
  IF EXTRACT(YEAR FROM v_stu.enrollment_date) = 2023 THEN
    DBMS_OUTPUT.PUT_LINE('First-year cohort (2023)');
  ELSE
    DBMS_OUTPUT.PUT_LINE('Joined in ' || EXTRACT(YEAR FROM v_stu.enrollment_date));
  END IF;
 END;
/

-- ===========================================
-- TASK D1: Score to Grade Conversion
-- Student:keza uluat kendra| ID:29083
-- ===========================================
 DECLARE
 v_score    enrollments.score%TYPE;
 v_grade    enrollments.grade%TYPE;
 v_computed VARCHAR2(20);
 BEGIN
  SELECT score, grade INTO v_score, v_grade
   FROM enrollments
 WHERE enrollment_id = 5;

  -- Searched CASE statement: the NULL test must come first,
  -- because NULL >= 90 is never TRUE and would fall through to 'F'.
 CASE
    WHEN v_score IS NULL THEN v_computed := 'Not yet graded';
    WHEN v_score >= 90   THEN v_computed := 'A';
   WHEN v_score >= 80   THEN v_computed := 'B';
  WHEN v_score >= 70   THEN v_computed := 'C';
   WHEN v_score >= 60   THEN v_computed := 'D';
   ELSE                      v_computed := 'F';
 END CASE;

 DBMS_OUTPUT.PUT_LINE('Score: '          || NVL(TO_CHAR(v_score), 'NULL'));
  DBMS_OUTPUT.PUT_LINE('Stored grade: '   || NVL(v_grade, 'NULL'));
  DBMS_OUTPUT.PUT_LINE('Computed grade: ' || v_computed);

  IF v_grade = v_computed THEN
    DBMS_OUTPUT.PUT_LINE('Grade match: YES');
  ELSE
    DBMS_OUTPUT.PUT_LINE('Grade match: NO (stored ' || NVL(v_grade, 'NULL') ||
                         ', computed ' || v_computed || ')');
 END IF;
 END;
/

-- ===========================================
-- TASK D2: Department Building Codes
-- Student:keza uluat kendra| ID:29083
-- ===========================================
 DECLARE
  v_dept     departments%ROWTYPE;
  v_building VARCHAR2(40);
 BEGIN
 SELECT * INTO v_dept FROM departments WHERE department_name = 'Computer Science';

  -- Simple CASE: compares ONE expression against fixed values
  CASE v_dept.department_name
    WHEN 'Computer Science' THEN v_building := 'BLD-CS | ICT Wing';
    WHEN 'Mathematics'      THEN v_building := 'BLD-MT | Science Wing';
    WHEN 'Business'         THEN v_building := 'BLD-BS | Commerce Wing';
    WHEN 'Engineering'      THEN v_building := 'BLD-EN | Technical Wing';
    WHEN 'Psychology'       THEN v_building := 'BLD-PS | Humanities Wing';
    ELSE                         v_building := 'BLD-GN | General Wing';
  END CASE;

  DBMS_OUTPUT.PUT_LINE('Department: ' || v_dept.department_name);
  DBMS_OUTPUT.PUT_LINE('Building: '   || v_building);
 DBMS_OUTPUT.PUT_LINE('Budget: RWF ' || TRIM(TO_CHAR(v_dept.budget, '999,999,999')));

  -- CASE expression inside PUT_LINE (it returns a value, unlike a CASE statement)
  DBMS_OUTPUT.PUT_LINE('Budget Status: ' ||
    CASE
      WHEN v_dept.budget > 600000  THEN 'Well Funded'
      WHEN v_dept.budget >= 400000 THEN 'Adequately Funded'
      ELSE 'Underfunded'
    END);
 END;
/

-- ===========================================
-- TASK D3: Job Title Rank
-- Student:keza uluat kendra| ID:29083
-- ===========================================
DECLARE
  v_emp        employees%ROWTYPE;
  v_rank       NUMBER;
  v_rank_title VARCHAR2(30);
BEGIN
  SELECT * INTO v_emp FROM employees WHERE employee_id = 14;

  -- Searched CASE: exact matches first, then LIKE for "contains" rules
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
  DBMS_OUTPUT.PUT_LINE('Rank: '      || v_rank || ' (' || v_rank_title || ')');
  DBMS_OUTPUT.PUT_LINE('Salary: RWF ' || TRIM(TO_CHAR(v_emp.salary, '999,999')));

  -- "Rank 2 or better" means the number is 2 or LOWER (1 is the best)
  IF v_rank <= 2 AND v_emp.salary < 100000 THEN
    DBMS_OUTPUT.PUT_LINE('Promotion eligible');
  ELSE
    DBMS_OUTPUT.PUT_LINE('Not eligible for promotion yet');
  END IF;
END;
/
-- ===========================================
-- TASK E1: Basic LOOP - Tuition Fee Calculator
-- Student:keza uluat kendra| ID:29083
-- ===========================================

SET SERVEROUTPUT ON

DECLARE
  c_fee_per_credit CONSTANT NUMBER := 150000;   -- tuition per credit in RWF

  -- Cursor reads the courses in course_id order, starting from 101,
  -- so the loop can fetch one course at a time
  CURSOR course_cursor IS
    SELECT course_id, course_name, credits
    FROM courses
    WHERE course_id >= 101
    ORDER BY course_id;

  v_course_id     courses.course_id%TYPE;
  v_name          courses.course_name%TYPE;
  v_credits       courses.credits%TYPE;

  v_total_credits NUMBER := 0;   -- running total of credits
  v_total_tuition NUMBER := 0;   -- running total of tuition

BEGIN
  OPEN course_cursor;

  LOOP
    FETCH course_cursor INTO v_course_id, v_name, v_credits;

    -- Safety stop in case the courses run out before reaching 15 credits
    EXIT WHEN course_cursor%NOTFOUND;

    v_total_credits := v_total_credits + v_credits;
    v_total_tuition := v_total_credits * c_fee_per_credit;

    -- TRIM removes the padding spaces TO_CHAR adds in front of the number
    DBMS_OUTPUT.PUT_LINE(
      'Added: ' || v_name || ' (' || v_credits || ')' ||
      ' | Total: ' || v_total_credits ||
      ' credits | RWF ' ||
      TRIM(TO_CHAR(v_total_tuition, '999,999,999'))
    );
    -- Main exit condition: stop once we reach 15 credits or more
    EXIT WHEN v_total_credits >= 15;
  END LOOP;
  CLOSE course_cursor;
  DBMS_OUTPUT.PUT_LINE('Final total: ' || v_total_credits ||
                       ' credits | RWF ' ||
                       TRIM(TO_CHAR(v_total_tuition, '999,999,999')));

  DBMS_OUTPUT.PUT_LINE('Average cost per credit: RWF ' ||
                       TRIM(TO_CHAR(v_total_tuition / v_total_credits, '999,999')));
END;
/
-- ===========================================
-- TASK E2: WHILE Loop - Department Salary Report
-- Student: keza uluat kendra | ID: 29083
-- ===========================================
SET SERVEROUTPUT ON
DECLARE
  -- explicit cursor over the Computer Science employees
  CURSOR c_cs IS
    SELECT first_name, last_name, salary
      FROM employees
     WHERE department = 'Computer Science'
     ORDER BY employee_id;

  v_rec         c_cs%ROWTYPE;                 -- one fetched row
  v_count       NUMBER := 0;                  -- employees counted
  v_total       NUMBER := 0;                  -- running salary bill
  v_high        NUMBER := 0;                  -- salary > 75,000
  v_low         NUMBER := 0;                  -- salary < 65,000
  v_top_name    VARCHAR2(101);                -- highest paid employee's name
  v_top_salary  employees.salary%TYPE := 0;   -- highest salary seen so far
BEGIN
  OPEN c_cs;
  FETCH c_cs INTO v_rec;        -- first fetch BEFORE the loop
  WHILE c_cs%FOUND LOOP         -- keep going while a row was found
    v_count := v_count + 1;
    v_total := v_total + v_rec.salary;

    IF v_rec.salary > 75000 THEN v_high := v_high + 1; END IF;
    IF v_rec.salary < 65000 THEN v_low  := v_low  + 1; END IF;

    -- strict ">" keeps the FIRST employee (lowest employee_id) if salaries tie
    IF v_rec.salary > v_top_salary THEN
      v_top_salary := v_rec.salary;
      v_top_name   := v_rec.first_name || ' ' || v_rec.last_name;
    END IF;

    FETCH c_cs INTO v_rec;      -- fetch the next row at the END of the loop body
  END LOOP;
  CLOSE c_cs;

  DBMS_OUTPUT.PUT_LINE('===== Computer Science Salary Report =====');
  DBMS_OUTPUT.PUT_LINE('Total Employees: ' || v_count);
  DBMS_OUTPUT.PUT_LINE('Total Salary Bill: RWF ' || TRIM(TO_CHAR(v_total, '999,999,999')));
  DBMS_OUTPUT.PUT_LINE('Average Salary: RWF ' || TO_CHAR(v_total / v_count, 'FM999,999,999.00'));
  DBMS_OUTPUT.PUT_LINE('High Earners (>75k): ' || v_high);
  DBMS_OUTPUT.PUT_LINE('Low Earners (<65k): ' || v_low);
  DBMS_OUTPUT.PUT_LINE('Highest Paid: ' || v_top_name || ' - RWF ' || TRIM(TO_CHAR(v_top_salary, '999,999')));
  DBMS_OUTPUT.PUT_LINE('==========================================');
END;
/
-- ===========================================
-- TASK E3: FOR Loop - Academic Performance Table
-- Student:keza uluat kendra| ID:29083
-- ===========================================
DECLARE
  v_name        VARCHAR2(101);
  v_gpa         students.gpa%TYPE;
  v_enrolled    NUMBER;
  v_perf        VARCHAR2(20);
  v_load        VARCHAR2(20);
  v_printed     NUMBER := 0;
  -- one counter per performance label
  v_summa NUMBER := 0;  v_magna NUMBER := 0;  v_cum NUMBER := 0;
  v_sat   NUMBER := 0;  v_prob  NUMBER := 0;
BEGIN
  FOR i IN 1001 .. 1010 LOOP    -- numeric FOR loop over the student IDs
    SELECT first_name || ' ' || last_name, gpa
      INTO v_name, v_gpa
      FROM students
     WHERE student_id = i;

    SELECT COUNT(*) INTO v_enrolled
      FROM enrollments
     WHERE student_id = i;

    -- first CASE: performance label (highest threshold first)
    v_perf := CASE
                WHEN v_gpa >= 3.9 THEN 'Summa Cum Laude'
                WHEN v_gpa >= 3.7 THEN 'Magna Cum Laude'
                WHEN v_gpa >= 3.5 THEN 'Cum Laude'
                WHEN v_gpa >= 3.0 THEN 'Satisfactory'
                ELSE 'Probation'
              END;

    -- second CASE: course load
    v_load := CASE
                WHEN v_enrolled <= 1 THEN 'Under-enrolled'
                WHEN v_enrolled <= 3 THEN 'Normal Load'
                ELSE 'Full Load'
              END;

    -- tally the label counts
    CASE v_perf
      WHEN 'Summa Cum Laude' THEN v_summa := v_summa + 1;
      WHEN 'Magna Cum Laude' THEN v_magna := v_magna + 1;
      WHEN 'Cum Laude'       THEN v_cum   := v_cum   + 1;
      WHEN 'Satisfactory'    THEN v_sat   := v_sat   + 1;
      ELSE                        v_prob  := v_prob  + 1;
    END CASE;

    v_printed := v_printed + 1;
    DBMS_OUTPUT.PUT_LINE('ID:' || i || ' | ' || v_name || ' | GPA:' || v_gpa
                         || ' | ' || v_perf || ' | ' || v_load);
  END LOOP;

  DBMS_OUTPUT.PUT_LINE('-----------------------------------');
  DBMS_OUTPUT.PUT_LINE('Students printed: ' || v_printed);
  DBMS_OUTPUT.PUT_LINE('Summa Cum Laude: ' || v_summa);
  DBMS_OUTPUT.PUT_LINE('Magna Cum Laude: ' || v_magna);
  DBMS_OUTPUT.PUT_LINE('Cum Laude: '       || v_cum);
  DBMS_OUTPUT.PUT_LINE('Satisfactory: '    || v_sat);
  DBMS_OUTPUT.PUT_LINE('Probation: '       || v_prob);
END;
/

-- ===========================================
-- TASK F1: Combined Challenge - Employee Profile Report
-- Student:keza uluat kendra| ID:29083
-- ===========================================
SET SERVEROUTPUT ON
DECLARE
  v_emp          employees%ROWTYPE;
  v_years        NUMBER;
  v_service      VARCHAR2(20);
  v_grade        NUMBER;
  v_raise_status VARCHAR2(30);
  v_proposed     NUMBER;
  v_colleagues   NUMBER := 0;   -- colleagues excluding Tom
  v_max_salary   NUMBER := 0;   -- highest salary in the department
  v_earn_more    NUMBER := 0;   -- colleagues earning more than Tom
BEGIN
  -- STEP 1: Profile
  SELECT * INTO v_emp FROM employees WHERE employee_id = 5;
  v_years := MONTHS_BETWEEN(SYSDATE, v_emp.hire_date) / 12;

  IF v_years < 2 THEN
    v_service := 'Probationary';
  ELSIF v_years <= 5 THEN
    v_service := 'Confirmed';
  ELSE
    v_service := 'Senior Staff';
  END IF;

  -- STEP 2: Salary analysis
  -- Pay grade ranges (my own design):
  --   Grade 1: below 50,000      Grade 2: 50,000 - 64,999
  --   Grade 3: 65,000 - 79,999   Grade 4: 80,000 - 94,999
  --   Grade 5: 95,000 and above
  v_grade := CASE
               WHEN v_emp.salary < 50000 THEN 1
               WHEN v_emp.salary < 65000 THEN 2
               WHEN v_emp.salary < 80000 THEN 3
               WHEN v_emp.salary < 95000 THEN 4
               ELSE 5
             END;

  IF v_years > 3 AND v_emp.salary < 85000 THEN
    v_raise_status := 'Raise recommended';
    v_proposed     := v_emp.salary * 1.10;
    ELSE
    v_raise_status := 'No raise due';
    -- No raise is due, so the "proposed" salary is simply the current salary
    v_proposed     := v_emp.salary;
  END IF;

  -- STEP 3: Department summary using a FOR loop over Tom's department
  FOR r IN (SELECT employee_id, salary
              FROM employees
             WHERE department = v_emp.department) LOOP
    IF r.employee_id <> v_emp.employee_id THEN
      v_colleagues := v_colleagues + 1;
      IF r.salary > v_emp.salary THEN
        v_earn_more := v_earn_more + 1;
      END IF;
    END IF;
    IF r.salary > v_max_salary THEN
      v_max_salary := r.salary;
    END IF;
  END LOOP;

  -- STEP 4: Report
  DBMS_OUTPUT.PUT_LINE('========================================');
  DBMS_OUTPUT.PUT_LINE(' EMPLOYEE PROFILE REPORT');
  DBMS_OUTPUT.PUT_LINE(' AUCA Staff Records System');
  DBMS_OUTPUT.PUT_LINE('========================================');
  DBMS_OUTPUT.PUT_LINE('Employee: ' || v_emp.first_name || ' ' || v_emp.last_name
                       || ' (ID: ' || v_emp.employee_id || ')');
  DBMS_OUTPUT.PUT_LINE('Department: ' || v_emp.department);
  DBMS_OUTPUT.PUT_LINE('Job Title: '  || v_emp.job_title);
  DBMS_OUTPUT.PUT_LINE('Hire Date: '  || TO_CHAR(v_emp.hire_date, 'DD-MON-YY')
                       || ' | Years of Service: ' || TO_CHAR(v_years, 'FM990.0'));
  DBMS_OUTPUT.PUT_LINE('Service Status: ' || v_service);
  DBMS_OUTPUT.PUT_LINE('----------------------------------------');
  DBMS_OUTPUT.PUT_LINE('Salary: RWF ' || TRIM(TO_CHAR(v_emp.salary, '999,999'))
                       || ' | Pay Grade: ' || v_grade);
  DBMS_OUTPUT.PUT_LINE('Raise Status: ' || v_raise_status);
  DBMS_OUTPUT.PUT_LINE('Proposed Salary: RWF ' || TRIM(TO_CHAR(v_proposed, '999,999')));
  DBMS_OUTPUT.PUT_LINE('----------------------------------------');
  DBMS_OUTPUT.PUT_LINE('Dept. Colleagues: ' || v_colleagues);
  DBMS_OUTPUT.PUT_LINE('Dept. Highest Salary: RWF ' || TRIM(TO_CHAR(v_max_salary, '999,999')));
  DBMS_OUTPUT.PUT_LINE('Colleagues Earning More: ' || v_earn_more);
  DBMS_OUTPUT.PUT_LINE('========================================');
END;
/

-- ===========================================
-- TASK G1: Plain SQL equivalent of the E2 report
--  Student:keza uluat kendra| ID:29083
-- ===========================================
-- KEEP (DENSE_RANK FIRST ...) picks the row with the highest salary.
-- If two employees tie, the lowest employee_id wins, which is the same
-- tie-break E2 uses (it keeps the first row it sees with the top salary).
SELECT COUNT(*)                                   AS total_employees,
       SUM(salary)                                AS total_salary_bill,
       ROUND(AVG(salary), 2)                      AS avg_salary,
       COUNT(CASE WHEN salary > 75000 THEN 1 END) AS high_earners,
       COUNT(CASE WHEN salary < 65000 THEN 1 END) AS low_earners,
       MAX(first_name || ' ' || last_name)
         KEEP (DENSE_RANK FIRST ORDER BY salary DESC, employee_id) AS highest_paid_name,
       MAX(salary)                                AS highest_salary
FROM   employees
WHERE  department = 'Computer Science';