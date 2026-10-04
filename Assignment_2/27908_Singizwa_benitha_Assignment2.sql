--------------------------------------------------------------------------------
-- INSY 8311 - Database Development with PL/SQL
-- Assignment 2
-- Names:  Singizwa Benitha
-- ID: 27908
--------------------------------------------------------------------------------
--SECTION A: PL/SQL RECAP
--------------------------------------------------------------------------------    
-- ===========================================================
-- TASK A1(a): Department overview
-- Student: SINGIZWA Benitha | ID: 27908
-- ============================================================

SELECT departments.department_name, departments.location , count (employees.employee_id) as Number_of_Employees, NVL(sum(employees.salary), 0) as Total_Salary_Bill ,NVL(ROUND(AVG(employees.salary), 2), 0) as Average_Salary,(SELECT COUNT(*) FROM COURSES c WHERE c.DEPARTMENT = departments.DEPARTMENT_NAME) as Total_Courses from departments
left join employees on departments.DEPARTMENT_NAME=employees.DEPARTMENT
Group by departments.department_name, departments.location
Order by total_salary_bill desc;
-- ============================================================
-- TASK A1(b): Departments over budget
-- Student: SINGIZWA Benitha | ID: 27908
-- ============================================================

SELECT d.department_name,
       d.budget,
       SUM(e.salary)            AS total_salary_bill,
       SUM(e.salary) - d.budget AS amount_over_budget
FROM   departments d
JOIN   employees e
       ON e.department = d.department_name
GROUP BY d.department_name, d.budget
HAVING SUM(e.salary) > d.budget;
-----------------------------------------------------------------------
--Section B: Variables, %TYPE, %ROWTYPE and DBMS_OUTPUT
-----------------------------------------------------------------------
-- ============================================================
-- TASK B1: Variables and DBMS_OUTPUT
-- Student: SINGIZWA Benitha | ID: 27908
-- ============================================================

SET SERVEROUTPUT ON;
DECLARE
  v_course_name  VARCHAR2(100) := 'Database Management Systems';
  v_credits      NUMBER(1)     := 4;
  v_sem_start    DATE          := DATE '2024-09-01';
  v_is_heavy     BOOLEAN;
  v_heavy_text   VARCHAR2(5);
BEGIN
  v_is_heavy := (v_credits >= 3);          -- TRUE when credits are 3 or more

  IF v_is_heavy THEN                       -- BOOLEAN -> text
    v_heavy_text := 'TRUE';
  ELSE
    v_heavy_text := 'FALSE';
  END IF;

  DBMS_OUTPUT.PUT_LINE('Course: '         || v_course_name);
  DBMS_OUTPUT.PUT_LINE('Credits: '        || v_credits);
  DBMS_OUTPUT.PUT_LINE('Semester Start: ' || TO_CHAR(v_sem_start, 'DD-MON-YY'));
  DBMS_OUTPUT.PUT_LINE('Heavy Course: '   || v_heavy_text);
END;
/
-- ============================================================
-- TASK B2: SELECT INTO with %TYPE
-- Student: SINGIZWA Benitha | ID: 27908
-- ============================================================

SET SERVEROUTPUT ON;
DECLARE
  v_name      courses.course_name%TYPE;
  v_instr     courses.instructor%TYPE;
  v_credits   courses.credits%TYPE;
  v_max       courses.max_students%TYPE;
BEGIN
  SELECT course_name, instructor, credits, max_students
    INTO v_name, v_instr, v_credits, v_max
    FROM courses
   WHERE course_id = 110;

  DBMS_OUTPUT.PUT_LINE('Course: '       || v_name);
  DBMS_OUTPUT.PUT_LINE('Instructor: '   || v_instr);
  DBMS_OUTPUT.PUT_LINE('Credits: '      || v_credits);
  DBMS_OUTPUT.PUT_LINE('Max Students: ' || v_max);

  IF v_max <= 25 THEN                      -- 25 or fewer seats
    DBMS_OUTPUT.PUT_LINE('Limited seats available!');
  END IF;
END;
/
-- ============================================================
-- TASK B3: %ROWTYPE
-- Student: SINGIZWA Benitha | ID: 27908
-- ============================================================


SET SERVEROUTPUT ON;
DECLARE
  v_emp   employees%ROWTYPE;
  v_years NUMBER;
BEGIN
  SELECT * INTO v_emp
    FROM employees
   WHERE employee_id = 22;

  -- complete years worked = whole years between hire date and today
  v_years := TRUNC(MONTHS_BETWEEN(SYSDATE, v_emp.hire_date) / 12);

  DBMS_OUTPUT.PUT_LINE('Name: '       || v_emp.first_name || ' ' || v_emp.last_name);
  DBMS_OUTPUT.PUT_LINE('Department: ' || v_emp.department);
  DBMS_OUTPUT.PUT_LINE('Salary: RWF ' || TO_CHAR(v_emp.salary, 'FM999,999,990.00'));
  DBMS_OUTPUT.PUT_LINE('Hire Year: '  || EXTRACT(YEAR FROM v_emp.hire_date));
  DBMS_OUTPUT.PUT_LINE('Complete Years Worked: ' || v_years);
END;
/
-----------------------------------------------------------------------
-- SECTION C: IF / ELSIF / ELSE CONDITIONS
-----------------------------------------------------------------------
-- ============================================================
-- TASK C1: Employee Commission Checker
-- Student: SINGIZWA Benitha | ID: 27908
-- ============================================================


SET SERVEROUTPUT ON;
DECLARE
  v_emp      employees%ROWTYPE;
  v_earnings NUMBER;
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

  -- NVL turns a NULL commission into 0 so the arithmetic still works
  v_earnings := v_emp.salary + (v_emp.salary * NVL(v_emp.commission_pct, 0));
  DBMS_OUTPUT.PUT_LINE('Employee: ' || v_emp.first_name || ' ' || v_emp.last_name);
  DBMS_OUTPUT.PUT_LINE('Total potential earnings: RWF ' || TO_CHAR(v_earnings, 'FM999,999,990.00'));
END;
/
-- ============================================================
-- TASK C2: Course Availability Check
-- Student: SINGIZWA Benitha | ID: 27908
-- ============================================================


SET SERVEROUTPUT ON;
DECLARE
  v_course   courses%ROWTYPE;
  v_enrolled NUMBER;
  v_status   VARCHAR2(50);
BEGIN
  SELECT * INTO v_course FROM courses WHERE course_id = 103;

  SELECT COUNT(*) INTO v_enrolled
    FROM enrollments
   WHERE course_id = v_course.course_id;

  IF v_enrolled < v_course.max_students * 0.5 THEN
    v_status := 'Open, plenty of seats available';
  ELSIF v_enrolled <= v_course.max_students * 0.8 THEN      -- 50% to 80%
    v_status := 'Filling up, limited seats';
  ELSIF v_enrolled < v_course.max_students THEN             -- above 80%, not full
    v_status := 'Almost full, enroll soon';
  ELSE                                                      -- at or over capacity
    v_status := 'FULL, enrollment closed';
  END IF;

  DBMS_OUTPUT.PUT_LINE('Course: '             || v_course.course_name);
  DBMS_OUTPUT.PUT_LINE('Maximum Capacity: '   || v_course.max_students);
  DBMS_OUTPUT.PUT_LINE('Current Enrollment: ' || v_enrolled);
  DBMS_OUTPUT.PUT_LINE('Availability: '       || v_status);
END;
/
--= ===========================================================
-- TASK C3: Student Age Check
-- Student: SINGIZWA Benitha | ID: 27908
-- ============================================================


SET SERVEROUTPUT ON;
DECLARE
  v_stu students%ROWTYPE;
  v_age NUMBER;
BEGIN
  SELECT * INTO v_stu FROM students WHERE student_id = 1020;

  v_age := TRUNC(MONTHS_BETWEEN(SYSDATE, v_stu.date_of_birth) / 12);

  DBMS_OUTPUT.PUT_LINE('Student: ' || v_stu.first_name || ' ' || v_stu.last_name);
  DBMS_OUTPUT.PUT_LINE('Age: '     || v_age);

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
----------------------------------------------------------------
-- SECTION D: CASE STATEMENTS AND EXPRESSIONS
----------------------------------------------------------------
-- ============================================================
-- TASK D1: Score to Grade Conversion
-- Student: SINGIZWA Benitha | ID: 27908
-- ============================================================


SET SERVEROUTPUT ON;

DECLARE
    v_score         enrollments.score%TYPE;
    v_stored_grade  enrollments.grade%TYPE;
    v_computed      VARCHAR2(20);
BEGIN
    SELECT score, grade
    INTO v_score, v_stored_grade
    FROM enrollments
    WHERE enrollment_id = 5;

    -- Searched CASE for grade conversion
    CASE
        WHEN v_score IS NULL THEN v_computed := 'Not yet graded';
        WHEN v_score >= 90 THEN v_computed := 'A';
        WHEN v_score >= 80 THEN v_computed := 'B';
        WHEN v_score >= 70 THEN v_computed := 'C';
        WHEN v_score >= 60 THEN v_computed := 'D';
        ELSE v_computed := 'F';
    END CASE;

    DBMS_OUTPUT.PUT_LINE('Score: ' || NVL(TO_CHAR(v_score), 'NULL'));
    DBMS_OUTPUT.PUT_LINE('Computed Grade: ' || v_computed);
    DBMS_OUTPUT.PUT_LINE('Stored Grade: ' || NVL(v_stored_grade, 'NULL'));

    -- Compare grades
    IF v_computed = v_stored_grade THEN
        DBMS_OUTPUT.PUT_LINE('Grade match: YES');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Grade match: NO (stored ' || v_stored_grade || ', computed ' || v_computed || ')');
    END IF;
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        DBMS_OUTPUT.PUT_LINE('Enrollment 5 not found.');
END;
/
-- TASK D2: Department Building Codes
SET SERVEROUTPUT ON; 
DECLARE
    v_dept      departments%ROWTYPE;
    v_building  VARCHAR2(50);
    v_budget_status VARCHAR2(30);
BEGIN
    SELECT *
    INTO v_dept
    FROM departments
    WHERE department_name = 'Computer Science';

    -- Simple CASE for building code
    CASE v_dept.department_name
        WHEN 'Computer Science' THEN v_building := 'BLD-CS | ICT Wing';
        WHEN 'Mathematics' THEN v_building := 'BLD-MT | Science Wing';
        WHEN 'Business' THEN v_building := 'BLD-BS | Commerce Wing';
        WHEN 'Engineering' THEN v_building := 'BLD-EN | Technical Wing';
        WHEN 'Psychology' THEN v_building := 'BLD-PS | Humanities Wing';
        ELSE v_building := 'BLD-GN | General Wing';
    END CASE;

    -- CASE expression for budget status
    v_budget_status := CASE
        WHEN v_dept.budget > 600000 THEN 'Well Funded'
        WHEN v_dept.budget BETWEEN 400000 AND 600000 THEN 'Adequately Funded'
        ELSE 'Underfunded'
    END;

    DBMS_OUTPUT.PUT_LINE('Department: ' || v_dept.department_name);
    DBMS_OUTPUT.PUT_LINE('Building Code: ' || v_building);
    DBMS_OUTPUT.PUT_LINE('Budget: RWF ' || TO_CHAR(v_dept.budget, '999,999'));
    DBMS_OUTPUT.PUT_LINE('Budget Status: ' || v_budget_status);
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        DBMS_OUTPUT.PUT_LINE('Computer Science department not found.');
END;
/
-- ============================================================
-- TASK D3: Job Title Rank
-- Student: SINGIZWA Benitha | ID: 27908
-- ============================================================


SET SERVEROUTPUT ON;
DECLARE
    v_emp           employees%ROWTYPE;
    v_rank_num      NUMBER;
    v_rank_title    VARCHAR2(30);
BEGIN
    SELECT *
    INTO v_emp
    FROM employees
    WHERE employee_id = 14;

    -- Searched CASE for rank assignment
    CASE
        WHEN v_emp.job_title = 'Full Professor' THEN
            v_rank_num := 1; v_rank_title := 'Senior Academic';
        WHEN v_emp.job_title = 'Associate Professor' THEN
            v_rank_num := 2; v_rank_title := 'Mid Academic';
        WHEN v_emp.job_title = 'Assistant Professor' THEN
            v_rank_num := 3; v_rank_title := 'Junior Academic';
        WHEN v_emp.job_title LIKE '%Developer%' OR v_emp.job_title LIKE '%Engineer%' THEN
            v_rank_num := 4; v_rank_title := 'Technical Staff';
        WHEN v_emp.job_title LIKE '%Admin%' OR v_emp.job_title LIKE '%Coordinator%' THEN
            v_rank_num := 5; v_rank_title := 'Administrative Staff';
        ELSE
            v_rank_num := 6; v_rank_title := 'General Staff';
    END CASE;

    DBMS_OUTPUT.PUT_LINE('Employee: ' || v_emp.first_name || ' ' || v_emp.last_name);
    DBMS_OUTPUT.PUT_LINE('Job Title: ' || v_emp.job_title);
    DBMS_OUTPUT.PUT_LINE('Rank: ' || v_rank_num || ' - ' || v_rank_title);
    DBMS_OUTPUT.PUT_LINE('Salary: RWF ' || TO_CHAR(v_emp.salary, '999,999'));

    -- Promotion eligibility
    IF v_rank_num <= 2 AND v_emp.salary < 100000 THEN
        DBMS_OUTPUT.PUT_LINE('Promotion eligible');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Not eligible for promotion yet');
    END IF;
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        DBMS_OUTPUT.PUT_LINE('Employee 14 not found.');
END;
/
---------------------------------------------------------------
-- SECTION E: LOOPS
---------------------------------------------------------------
-- ============================================================
-- TASK E1: Basic LOOP - Tuition Fee Calculator
-- Student: SINGIZWA Benitha | ID: 27908
-- ============================================================


SET SERVEROUTPUT ON;
DECLARE
    v_course_id     NUMBER := 101;
    v_course_name   courses.course_name%TYPE;
    v_credits       courses.credits%TYPE;
    v_total_credits NUMBER := 0;
    v_total_tuition NUMBER := 0;
    v_tuition_per_credit CONSTANT NUMBER := 150000;
    v_avg_cost      NUMBER;
BEGIN
    LOOP
        -- Fetch course details
        BEGIN
            SELECT course_name, credits
            INTO v_course_name, v_credits
            FROM courses
            WHERE course_id = v_course_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                EXIT; -- No more courses
        END;

        -- Add to totals
        v_total_credits := v_total_credits + v_credits;
        v_total_tuition := v_total_tuition + (v_credits * v_tuition_per_credit);

        DBMS_OUTPUT.PUT_LINE('Added: ' || v_course_name || ' (' || v_credits || ') | Total: ' 
            || v_total_credits || ' credits | RWF ' || TO_CHAR(v_total_tuition, '999,999,999'));

        -- Exit condition
        EXIT WHEN v_total_credits >= 15;

        v_course_id := v_course_id + 1;
    END LOOP;

    -- Calculate average cost per credit
    IF v_total_credits > 0 THEN
        v_avg_cost := v_total_tuition / v_total_credits;
    ELSE
        v_avg_cost := 0;
    END IF;

    DBMS_OUTPUT.PUT_LINE('---');
    DBMS_OUTPUT.PUT_LINE('Final Total Credits: ' || v_total_credits);
    DBMS_OUTPUT.PUT_LINE('Final Total Tuition: RWF ' || TO_CHAR(v_total_tuition, '999,999,999'));
    DBMS_OUTPUT.PUT_LINE('Average Cost per Credit: RWF ' || TO_CHAR(v_avg_cost, '999,999.00'));
END;
/
-- ============================================================
-- TASK E2: WHILE Loop - Department Salary Report
-- Student: SINGIZWA Benitha | ID: 27908
-- ============================================================


SET SERVEROUTPUT ON;
DECLARE
  c_dept CONSTANT employees.department%TYPE := 'Computer Science';
  CURSOR c_emp IS
    SELECT first_name, last_name, salary
      FROM employees
     WHERE department = c_dept
     ORDER BY employee_id;

  v_rec       c_emp%ROWTYPE;
  v_count     PLS_INTEGER := 0;
  v_total     NUMBER      := 0;
  v_avg       NUMBER      := 0;
  v_high      PLS_INTEGER := 0;     -- salary > 75,000
  v_low       PLS_INTEGER := 0;     -- salary < 65,000
  v_top_name  VARCHAR2(101);
  v_top_sal   NUMBER      := 0;
BEGIN
  OPEN c_emp;
  FETCH c_emp INTO v_rec;

  WHILE c_emp%FOUND LOOP
    v_count := v_count + 1;
    v_total := v_total + v_rec.salary;

    IF v_rec.salary > 75000 THEN v_high := v_high + 1; END IF;
    IF v_rec.salary < 65000 THEN v_low  := v_low  + 1; END IF;

    IF v_rec.salary > v_top_sal THEN            -- track highest paid
      v_top_sal  := v_rec.salary;
      v_top_name := v_rec.first_name || ' ' || v_rec.last_name;
    END IF;

    FETCH c_emp INTO v_rec;                     -- next row
  END LOOP;

  CLOSE c_emp;

  IF v_count > 0 THEN                           -- avoid dividing by zero
    v_avg := ROUND(v_total / v_count, 2);
  END IF;

  DBMS_OUTPUT.PUT_LINE('===== ' || c_dept || ' Salary Report =====');
  DBMS_OUTPUT.PUT_LINE('Total Employees: '   || v_count);
  DBMS_OUTPUT.PUT_LINE('Total Salary Bill: RWF ' || TO_CHAR(v_total, 'FM999,999,999'));
  DBMS_OUTPUT.PUT_LINE('Average Salary: RWF '    || TO_CHAR(v_avg, 'FM999,999,990.00'));
  DBMS_OUTPUT.PUT_LINE('High Earners (>75k): '   || v_high);
  DBMS_OUTPUT.PUT_LINE('Low Earners (<65k): '    || v_low);
  DBMS_OUTPUT.PUT_LINE('Highest Paid: ' || v_top_name || ' - RWF ' ||
                       TO_CHAR(v_top_sal, 'FM999,999,999'));
  DBMS_OUTPUT.PUT_LINE('==========================================');
END;
/
-- ============================================================
-- TASK E3: FOR Loop - Academic Performance Table
-- Student: SINGIZWA Benitha | ID: 27908
-- ============================================================


SET SERVEROUTPUT ON;
DECLARE
  v_first    students.first_name%TYPE;
  v_last     students.last_name%TYPE;
  v_gpa      students.gpa%TYPE;
  v_enr      PLS_INTEGER;
  v_label    VARCHAR2(20);
  v_load     VARCHAR2(20);
  v_printed  PLS_INTEGER := 0;
  v_summa    PLS_INTEGER := 0;
  v_magna    PLS_INTEGER := 0;
  v_cum      PLS_INTEGER := 0;
  v_satis    PLS_INTEGER := 0;
  v_prob     PLS_INTEGER := 0;
BEGIN
  FOR i IN 1001..1010 LOOP
    SELECT first_name, last_name, gpa
      INTO v_first, v_last, v_gpa
      FROM students
     WHERE student_id = i;

    SELECT COUNT(*) INTO v_enr
      FROM enrollments
     WHERE student_id = i;

    -- CASE 1: performance label (and its counter)
    CASE
      WHEN v_gpa >= 3.9 THEN v_label := 'Summa Cum Laude'; v_summa := v_summa + 1;
      WHEN v_gpa >= 3.7 THEN v_label := 'Magna Cum Laude'; v_magna := v_magna + 1;
      WHEN v_gpa >= 3.5 THEN v_label := 'Cum Laude';       v_cum   := v_cum   + 1;
      WHEN v_gpa >= 3.0 THEN v_label := 'Satisfactory';    v_satis := v_satis + 1;
      ELSE                   v_label := 'Probation';       v_prob  := v_prob  + 1;
    END CASE;

    -- CASE 2: course load
    CASE
      WHEN v_enr <= 1 THEN v_load := 'Under-enrolled';
      WHEN v_enr <= 3 THEN v_load := 'Normal Load';
      ELSE                 v_load := 'Full Load';
    END CASE;

    DBMS_OUTPUT.PUT_LINE('ID:' || i ||
                         ' | ' || RPAD(v_first || ' ' || v_last, 15) ||
                         ' | GPA:' || v_gpa ||
                         ' | ' || RPAD(v_label, 18) ||
                         ' | ' || v_load);
    v_printed := v_printed + 1;
  END LOOP;

  DBMS_OUTPUT.PUT_LINE('-----------------------------------');
  DBMS_OUTPUT.PUT_LINE('Students printed: ' || v_printed);
  DBMS_OUTPUT.PUT_LINE('Summa Cum Laude: '  || v_summa);
  DBMS_OUTPUT.PUT_LINE('Magna Cum Laude: '  || v_magna);
  DBMS_OUTPUT.PUT_LINE('Cum Laude: '        || v_cum);
  DBMS_OUTPUT.PUT_LINE('Satisfactory: '     || v_satis);
  DBMS_OUTPUT.PUT_LINE('Probation: '        || v_prob);
END;
/
---------------------------------------------------------------
--Section F: Combined Challenge
---------------------------------------------------------------
-- ============================================================
--F1: Combined Challenge - Student Enrollment and Performance Summary
-- Student: SINGIZWA Benitha | ID: 27908
-- ============================================================


SET SERVEROUTPUT ON;
DECLARE
  v_emp        employees%ROWTYPE;
  v_years      NUMBER;
  v_status     VARCHAR2(20);
  v_grade      PLS_INTEGER;
  v_raise_msg  VARCHAR2(30);
  v_proposed   NUMBER;
  v_colleagues PLS_INTEGER := 0;
  v_max_sal    NUMBER      := 0;
  v_earn_more  PLS_INTEGER := 0;
BEGIN
  -- STEP 1: Profile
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
  CASE
    WHEN v_emp.salary < 50000 THEN v_grade := 1;
    WHEN v_emp.salary < 65000 THEN v_grade := 2;
    WHEN v_emp.salary < 80000 THEN v_grade := 3;
    WHEN v_emp.salary < 95000 THEN v_grade := 4;
    ELSE                           v_grade := 5;
  END CASE;

  IF v_years > 3 AND v_emp.salary < 85000 THEN
    v_raise_msg := 'Raise recommended';
    v_proposed  := v_emp.salary * 1.10;          -- 10% increase
  ELSE
    v_raise_msg := 'No raise due';
    v_proposed  := v_emp.salary;                 -- unchanged
  END IF;

  -- STEP 3: Department summary with a FOR loop (cursor FOR loop)
  FOR r IN (SELECT employee_id, salary
              FROM employees
             WHERE department = v_emp.department) LOOP
    IF r.salary > v_max_sal THEN                 -- highest in department (incl. Tom)
      v_max_sal := r.salary;
    END IF;

    IF r.employee_id <> v_emp.employee_id THEN   -- colleagues exclude Tom
      v_colleagues := v_colleagues + 1;
      IF r.salary > v_emp.salary THEN
        v_earn_more := v_earn_more + 1;
      END IF;
    END IF;
  END LOOP;

  -- STEP 4: Report
  DBMS_OUTPUT.PUT_LINE('========================================');
  DBMS_OUTPUT.PUT_LINE('   EMPLOYEE PROFILE REPORT');
  DBMS_OUTPUT.PUT_LINE('   AUCA Staff Records System');
  DBMS_OUTPUT.PUT_LINE('========================================');
  DBMS_OUTPUT.PUT_LINE('Employee: ' || v_emp.first_name || ' ' || v_emp.last_name ||
                       ' (ID: ' || v_emp.employee_id || ')');
  DBMS_OUTPUT.PUT_LINE('Department: ' || v_emp.department);
  DBMS_OUTPUT.PUT_LINE('Job Title: '  || v_emp.job_title);
  DBMS_OUTPUT.PUT_LINE('Hire Date: '  || TO_CHAR(v_emp.hire_date, 'DD-MON-YY') ||
                       ' | Years of Service: ' || TO_CHAR(v_years, 'FM990.0'));
  DBMS_OUTPUT.PUT_LINE('Service Status: ' || v_status);
  DBMS_OUTPUT.PUT_LINE('----------------------------------------');
  DBMS_OUTPUT.PUT_LINE('Salary: RWF ' || TO_CHAR(v_emp.salary, 'FM999,999') ||
                       ' | Pay Grade: ' || v_grade);
  DBMS_OUTPUT.PUT_LINE('Raise Status: ' || v_raise_msg);
  DBMS_OUTPUT.PUT_LINE('Proposed Salary: RWF ' || TO_CHAR(v_proposed, 'FM999,999'));
  DBMS_OUTPUT.PUT_LINE('----------------------------------------');
  DBMS_OUTPUT.PUT_LINE('Dept. Colleagues: '       || v_colleagues);
  DBMS_OUTPUT.PUT_LINE('Dept. Highest Salary: RWF ' || TO_CHAR(v_max_sal, 'FM999,999'));
  DBMS_OUTPUT.PUT_LINE('Colleagues Earning More: ' || v_earn_more);
  DBMS_OUTPUT.PUT_LINE('========================================');
END;
/
---------------------------------------------------------------
--Section G: SQL
---------------------------------------------------------------
-- ============================================================
-- Student: SINGIZWA Benitha | ID: 27908
-- ============================================================


SELECT COUNT(*)                                   AS total_employees,
       SUM(salary)                                AS total_salary_bill,
       ROUND(AVG(salary), 2)                      AS average_salary,
       COUNT(CASE WHEN salary > 75000 THEN 1 END) AS high_earners,
       COUNT(CASE WHEN salary < 65000 THEN 1 END) AS low_earners,
       MAX(first_name || ' ' || last_name)
         KEEP (DENSE_RANK FIRST ORDER BY salary DESC) AS highest_paid_name,
       MAX(salary)                                AS highest_paid_salary
FROM   employees
WHERE  department = 'Computer Science';
