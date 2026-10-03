--------------------------------------------------------------------------------
-- INSY 8311 - Database Development with PL/SQL
-- Assignment 2
-- Names:  Singizwa Benitha
-- ID: 27908
--------------------------------------------------------------------------------
--SECTION A: PL/SQL RECAP
--------------------------------------------------------------------------------    
-- TASK A1(a): Department overview
SELECT departments.department_name, departments.location , count (employees.employee_id) as Number_of_Employees, NVL(sum(employees.salary), 0) as Total_Salary_Bill ,NVL(ROUND(AVG(employees.salary), 2), 0) as Average_Salary,(SELECT COUNT(*) FROM COURSES c WHERE c.DEPARTMENT = departments.DEPARTMENT_NAME) as Total_Courses from departments
left join employees on departments.DEPARTMENT_NAME=employees.DEPARTMENT
Group by departments.department_name, departments.location
Order by total_salary_bill desc;

-- TASK A1(b): Departments over budget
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
-- TASK B1: Variables and DBMS_OUTPUT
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
-- TASK B2: SELECT INTO with %TYPE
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
-- TASK B3: %ROWTYPE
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
-- TASK C1: Employee Commission Checker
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
-- TASK C2: Course Availability Check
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

-- TASK C3: Student Age Check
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
-- TASK D1: Score to Grade Conversion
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
-- TASK D3: Job Title Rank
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
