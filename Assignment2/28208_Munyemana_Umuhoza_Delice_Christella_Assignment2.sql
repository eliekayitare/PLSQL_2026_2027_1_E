SET SERVEROUTPUT ON

-- =============================================================
-- TASK A1(a): Department summary report
-- Student: Munyemana Umuhoza Delice Christella | ID: 28208
-- =============================================================
-- This query shows every department with its location, number of employees, total salary, average salary and number of courses.
-- A LEFT JOIN keeps departments that have no employees, and NVL shows 0 instead of empty.
-- The courses are counted with a separate subquery so the numbers stay correct.Results are sorted with the highest total salary first.
 
SELECT d.department_name,
       d.location,
       COUNT(e.employee_id)            AS num_employees,
       NVL(SUM(e.salary), 0)           AS total_salary_bill,
       NVL(ROUND(AVG(e.salary), 2), 0) AS avg_salary,
       (SELECT COUNT(*)
          FROM courses c
         WHERE c.department = d.department_name) AS num_courses
FROM   departments d
       LEFT JOIN employees e
              ON e.department = d.department_name
GROUP  BY d.department_name, d.location
ORDER  BY total_salary_bill DESC;


-- ===========================================================
-- TASK A1(b): Departments over budget
-- Student: Munyemana Umuhoza Delice Christella | ID: 28208
-- ============================================================
-- This query shows only the departments whose total salary is more than their budget.
-- It lists the budget, the total salary and the amount over budget.
-- GROUP BY adds up the salaries per department and HAVING keeps only the ones that go over the budget.

SELECT d.department_name,
       d.budget,
       SUM(e.salary)            AS total_salary_bill,
       SUM(e.salary) - d.budget AS over_budget
FROM   departments d
       JOIN employees e
         ON e.department = d.department_name
GROUP  BY d.department_name, d.budget
HAVING SUM(e.salary) > d.budget
ORDER  BY over_budget DESC;


-- ===========================================================
-- TASK B1: Variables and DBMS_OUTPUT
-- Student: Munyemana Umuhoza Delice Christella | ID: 28208
-- ===========================================================
-- This block declares four variables: a course name taken from the COURSES table, the credits, a semester start date and a TRUE/FALSE flag for heavy courses.
-- The flag is TRUE when credits are 3 or more. DBMS_OUTPUT cannot print a BOOLEAN, so the flag is changed to the text 'TRUE' or 'FALSE' before it is printed.

DECLARE
  v_course_name  VARCHAR2(100);
  v_credits      NUMBER(1) := 4;
  v_start_date   DATE := DATE '2024-09-01';
  v_heavy        BOOLEAN;
BEGIN
  SELECT course_name
  INTO   v_course_name
  FROM   courses
  WHERE  ROWNUM = 1;

  v_heavy := (v_credits >= 3);

  DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_name);
  DBMS_OUTPUT.PUT_LINE('Credits: ' || v_credits);
  DBMS_OUTPUT.PUT_LINE('Semester Start: ' || TO_CHAR(v_start_date, 'DD-MON-YY'));
  DBMS_OUTPUT.PUT_LINE('Heavy Course: ' || CASE WHEN v_heavy THEN 'TRUE' ELSE 'FALSE' END);
                       
END;
/


-- =============================================================
-- TASK B2: SELECT INTO with %TYPE
-- Student: Munyemana Umuhoza Delice Christella | ID: 28208
-- =============================================================
-- This block fetches the name, instructor, credits and maximum students of course 110 into variables declared with %TYPE, so each variable
-- takes the same data type as its column. It prints the four values and prints a warning message when the course has 25 seats or fewer.
DECLARE
  v_course_name  courses.course_name%TYPE;
  v_instructor   courses.instructor%TYPE;
  v_credits      courses.credits%TYPE;
  v_max_students courses.max_students%TYPE;
BEGIN
  SELECT course_name, instructor, credits, max_students
  INTO   v_course_name, v_instructor, v_credits, v_max_students
  FROM   courses
  WHERE  course_id = 110;

  DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_name);
  DBMS_OUTPUT.PUT_LINE('Instructor: ' || v_instructor);
  DBMS_OUTPUT.PUT_LINE('Credits: ' || v_credits);
  DBMS_OUTPUT.PUT_LINE('Max Students: ' || v_max_students);

  IF v_max_students <= 25 THEN
    DBMS_OUTPUT.PUT_LINE('Limited seats available!');
  END IF;
END;
/


-- ============================================================
-- TASK B3: Using %ROWTYPE
-- Student: Munyemana Umuhoza Delice Christella | ID: 28208
-- ============================================================
-- This block fetches the whole row of employee 22 into one variable declared with %ROWTYPE.
-- It prints her full name, department, salary and the year she was hired, which is taken with EXTRACT. 
-- It then works out how many complete years she has worked at the university from her hire date up to today and prints that number.

DECLARE
  v_emp         employees%ROWTYPE;
  v_hire_year   NUMBER(4);
  v_years_worked NUMBER(3);
BEGIN
  SELECT *
  INTO   v_emp
  FROM   employees
  WHERE  employee_id = 22;

  v_hire_year    := EXTRACT(YEAR FROM v_emp.hire_date);
  v_years_worked := TRUNC(MONTHS_BETWEEN(SYSDATE, v_emp.hire_date) / 12);

  DBMS_OUTPUT.PUT_LINE('Name: ' || v_emp.first_name || ' ' || v_emp.last_name);
  DBMS_OUTPUT.PUT_LINE('Department: ' || v_emp.department);
  DBMS_OUTPUT.PUT_LINE('Salary: ' || v_emp.salary);
  DBMS_OUTPUT.PUT_LINE('Hire Year: ' || v_hire_year);
  DBMS_OUTPUT.PUT_LINE('Complete Years Worked: ' || v_years_worked);
END;
/


-- ===========================================================
-- TASK C1: Employee commission checker
-- Student: Munyemana Umuhoza Delice Christella | ID: 28208
-- ===========================================================
-- This block fetches employee 1 and checks whether she or he has a commission and how high the salary is.
-- IF / ELSIF / ELSE then prints exactly one of the four messages. The block also prints the total potential earnings, which is the salary plus the commission amount.
-- NVL is used so that a missing commission counts as 0.
DECLARE
  v_first_name  employees.first_name%TYPE;
  v_last_name   employees.last_name%TYPE;
  v_salary      employees.salary%TYPE;
  v_commission  employees.commission_pct%TYPE;
  v_total       NUMBER;
BEGIN
  SELECT first_name, last_name, salary, commission_pct
  INTO   v_first_name, v_last_name, v_salary, v_commission
  FROM   employees
  WHERE  employee_id = 1;

  DBMS_OUTPUT.PUT_LINE('Employee: ' || v_first_name || ' ' || v_last_name);

  IF v_commission IS NOT NULL AND v_salary > 80000 THEN
    DBMS_OUTPUT.PUT_LINE('High-value manager with commission');
  ELSIF v_commission IS NOT NULL AND v_salary <= 80000 THEN
    DBMS_OUTPUT.PUT_LINE('Manager with commission, standard tier');
  ELSIF v_commission IS NULL AND v_salary > 90000 THEN
    DBMS_OUTPUT.PUT_LINE('Senior employee, consider adding a commission incentive');
  ELSE
    DBMS_OUTPUT.PUT_LINE('Standard employee profile');
  END IF;

  v_total := v_salary + (v_salary * NVL(v_commission, 0));
  DBMS_OUTPUT.PUT_LINE('Total potential earnings: ' || v_total);
END;
/


-- ==========================================================
-- TASK C2: Course availability check
-- Student: Munyemana Umuhoza Delice Christella | ID: 28208
-- ==========================================================
-- This block fetches course 103 and counts how many students are enrolled in it from the ENROLLMENTS table.
-- It then compares the enrollment with the maximum capacity: below 50% is open, up to 80% is filling up, above 80% but under the maximum is almost full,
-- and at the maximum or more the course is full. It prints the course name, capacity, current enrollment and the status.
DECLARE
  v_course_name  courses.course_name%TYPE;
  v_max_students courses.max_students%TYPE;
  v_enrolled     NUMBER;
  v_status       VARCHAR2(50);
BEGIN
  SELECT course_name, max_students
  INTO   v_course_name, v_max_students
  FROM   courses
  WHERE  course_id = 103;

  SELECT COUNT(*)
  INTO   v_enrolled
  FROM   enrollments
  WHERE  course_id = 103;

  IF v_enrolled >= v_max_students THEN
    v_status := 'FULL, enrollment closed';
  ELSIF v_enrolled < v_max_students * 0.5 THEN
    v_status := 'Open, plenty of seats available';
  ELSIF v_enrolled <= v_max_students * 0.8 THEN
    v_status := 'Filling up, limited seats';
  ELSE
    v_status := 'Almost full, enroll soon';
  END IF;

  DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_name);
  DBMS_OUTPUT.PUT_LINE('Maximum Capacity: ' || v_max_students);
  DBMS_OUTPUT.PUT_LINE('Current Enrollment: ' || v_enrolled);
  DBMS_OUTPUT.PUT_LINE('Status: ' || v_status);
END;
/


-- ===========================================================
-- TASK C3: Student age check
-- Student: Munyemana Umuhoza Delice Christella | ID: 28208
-- ==========================================================
-- This block fetches student 1020 into a %ROWTYPE variable and works out his age in whole years from his date of birth.
--  IF / ELSIF / ELSE prints the age group: under 18, 18 to 25, or over 25.
--  A separate IF then checks the year he enrolled and prints a note about his cohort.
DECLARE
  v_student  students%ROWTYPE;
  v_age      NUMBER(3);
BEGIN
  SELECT *
  INTO   v_student
  FROM   students
  WHERE  student_id = 1020;

  v_age := TRUNC(MONTHS_BETWEEN(SYSDATE, v_student.date_of_birth) / 12);

  DBMS_OUTPUT.PUT_LINE('Student: ' || v_student.first_name || ' ' || v_student.last_name);
  DBMS_OUTPUT.PUT_LINE('Age: ' || v_age);

  IF v_age < 18 THEN
    DBMS_OUTPUT.PUT_LINE('Minor student, parental consent required');
  ELSIF v_age <= 25 THEN
    DBMS_OUTPUT.PUT_LINE('Traditional student age');
  ELSE
    DBMS_OUTPUT.PUT_LINE('Mature student, eligible for the evening program');
  END IF;

  IF EXTRACT(YEAR FROM v_student.enrollment_date) = 2023 THEN
    DBMS_OUTPUT.PUT_LINE('First-year cohort (2023)');
  ELSE
    DBMS_OUTPUT.PUT_LINE('Joined in ' || EXTRACT(YEAR FROM v_student.enrollment_date));
  END IF;
END;
/


-- ==============================================================
-- TASK D1: Score to grade conversion
-- Student: Munyemana Umuhoza Delice Christella | ID: 28208
-- =============================================================
-- This block fetches the score and stored grade of enrollment 5. A searched CASE statement turns the score into a letter grade, and
-- gives 'Not yet graded' when the score is empty. The computed grade is then compared with the stored grade, and the block prints  whether they match or not.
DECLARE
  v_score    enrollments.score%TYPE;
  v_stored   enrollments.grade%TYPE;
  v_computed VARCHAR2(20);
BEGIN
  SELECT score, grade
  INTO   v_score, v_stored
  FROM   enrollments
  WHERE  enrollment_id = 5;

  CASE
    WHEN v_score IS NULL THEN v_computed := 'Not yet graded';
    WHEN v_score >= 90   THEN v_computed := 'A';
    WHEN v_score >= 80   THEN v_computed := 'B';
    WHEN v_score >= 70   THEN v_computed := 'C';
    WHEN v_score >= 60   THEN v_computed := 'D';
    ELSE v_computed := 'F';
  END CASE;

  DBMS_OUTPUT.PUT_LINE('Score: ' || NVL(TO_CHAR(v_score), 'NULL'));
  DBMS_OUTPUT.PUT_LINE('Stored Grade: ' || NVL(v_stored, 'NULL'));
  DBMS_OUTPUT.PUT_LINE('Computed Grade: ' || v_computed);

  IF v_stored = v_computed THEN
    DBMS_OUTPUT.PUT_LINE('Grade match: YES');
  ELSE
    DBMS_OUTPUT.PUT_LINE('Grade match: NO (stored ' || NVL(v_stored, 'NULL') ||
                         ', computed ' || v_computed || ')');
  END IF;
END;
/


-- =========================================================
-- TASK D2: Department building code and budget status
-- Student: Munyemana Umuhoza Delice Christella | ID: 28208
-- =========================================================
-- This block fetches the Computer Science row from DEPARTMENTS. 
-- A simple CASE on the department name gives the building code, and any  department that is not listed gets the general wing code
-- A CASE expression inside PUT_LINE then prints the budget status: above 600,000 is well funded, 400,000 to 600,000 is adequately funded,
-- and below 400,000 is underfunded.
DECLARE
  v_dept          departments%ROWTYPE;
  v_building_code VARCHAR2(50);
BEGIN
  SELECT *
  INTO   v_dept
  FROM   departments
  WHERE  department_name = 'Computer Science';

  v_building_code := CASE v_dept.department_name
                       WHEN 'Computer Science' THEN 'BLD-CS | ICT Wing'
                       WHEN 'Mathematics'      THEN 'BLD-MT | Science Wing'
                       WHEN 'Business'         THEN 'BLD-BS | Commerce Wing'
                       WHEN 'Engineering'      THEN 'BLD-EN | Technical Wing'
                       WHEN 'Psychology'       THEN 'BLD-PS | Humanities Wing'
                       ELSE 'BLD-GN | General Wing'
                     END;

  DBMS_OUTPUT.PUT_LINE('Department: ' || v_dept.department_name);
  DBMS_OUTPUT.PUT_LINE('Building Code: ' || v_building_code);
  DBMS_OUTPUT.PUT_LINE('Budget: ' || v_dept.budget);
  DBMS_OUTPUT.PUT_LINE('Budget Status: ' ||
                       CASE
                         WHEN v_dept.budget > 600000  THEN 'Well Funded'
                         WHEN v_dept.budget >= 400000 THEN 'Adequately Funded'
                         ELSE 'Underfunded'
                       END);
END;
/


-- =========================================================
-- TASK D3: Job title rank
-- Student: Munyemana Umuhoza Delice Christella | ID: 28208
-- ==========================================================
-- This block fetches employee 14 into a %ROWTYPE variable.
-- A searched CASE on the job title gives a rank number and a rank title. 
-- Titles that contain Developer, Engineer, Admin or Coordinator are found with LIKE
-- The block prints the name, job title, rank, rank title and salary.
-- An IF then prints whether the employee is eligible for promotion: the rank must be 2 or better and the salary below 100,000
DECLARE
  v_emp        employees%ROWTYPE;
  v_rank_no    NUMBER(1);
  v_rank_title VARCHAR2(30);
BEGIN
  SELECT *
  INTO   v_emp
  FROM   employees
  WHERE  employee_id = 14;

  CASE
    WHEN v_emp.job_title = 'Full Professor' THEN
      v_rank_no := 1;
      v_rank_title := 'Senior Academic';
    WHEN v_emp.job_title = 'Associate Professor' THEN
      v_rank_no := 2;
      v_rank_title := 'Mid Academic';
    WHEN v_emp.job_title = 'Assistant Professor' THEN
      v_rank_no := 3;
      v_rank_title := 'Junior Academic';
    WHEN v_emp.job_title LIKE '%Developer%' OR v_emp.job_title LIKE '%Engineer%' THEN
      v_rank_no := 4;
      v_rank_title := 'Technical Staff';
    WHEN v_emp.job_title LIKE '%Admin%' OR v_emp.job_title LIKE '%Coordinator%' THEN
      v_rank_no := 5;
      v_rank_title := 'Administrative Staff';
    ELSE
      v_rank_no := 6;
      v_rank_title := 'General Staff';
  END CASE;

  DBMS_OUTPUT.PUT_LINE('Employee: ' || v_emp.first_name || ' ' || v_emp.last_name);
  DBMS_OUTPUT.PUT_LINE('Job Title: ' || v_emp.job_title);
  DBMS_OUTPUT.PUT_LINE('Rank: ' || v_rank_no);
  DBMS_OUTPUT.PUT_LINE('Rank Title: ' || v_rank_title);
  DBMS_OUTPUT.PUT_LINE('Salary: ' || v_emp.salary);

  IF v_rank_no <= 2 AND v_emp.salary < 100000 THEN
    DBMS_OUTPUT.PUT_LINE('Promotion eligible');
  ELSE
    DBMS_OUTPUT.PUT_LINE('Not eligible for promotion yet');
  END IF;
END;
/


-- ==========================================================
-- TASK E1: Tuition fee calculator (basic LOOP)
-- Student: Munyemana Umuhoza Delice Christella | ID: 28208
-- ==========================================================
-- This block adds courses one at a time in course_id order, starting from course 101. Each course is fetched from COURSES with a cursor.
-- The loop keeps a running total of credits and tuition at RWF 150,000 per credit, prints one line for each course added, and exits when the total reaches 15 credits,
-- or more. After the loop it prints the final totals and the average cost per credit.

DECLARE
  c_rate          CONSTANT NUMBER := 150000;
  CURSOR c_courses IS
    SELECT course_name, credits
    FROM   courses
    WHERE  course_id >= 101
    ORDER  BY course_id;
  v_course_name   courses.course_name%TYPE;
  v_credits       courses.credits%TYPE;
  v_total_credits NUMBER := 0;
  v_total_tuition NUMBER := 0;
BEGIN
  OPEN c_courses;
  LOOP
    FETCH c_courses INTO v_course_name, v_credits;
    EXIT WHEN c_courses%NOTFOUND;

    v_total_credits := v_total_credits + v_credits;
    v_total_tuition := v_total_tuition + (v_credits * c_rate);

    DBMS_OUTPUT.PUT_LINE('Added: ' || v_course_name || ' (' || v_credits || ')' ||  ' | Total: ' || v_total_credits || ' credits' ||                       
                         ' | RWF ' || TO_CHAR(v_total_tuition, 'FM999,999,999'));

    EXIT WHEN v_total_credits >= 15;
  END LOOP;
  CLOSE c_courses;

  DBMS_OUTPUT.PUT_LINE('Final Total Credits: ' || v_total_credits);
  DBMS_OUTPUT.PUT_LINE('Final Total Tuition: RWF ' || TO_CHAR(v_total_tuition, 'FM999,999,999'));
  DBMS_OUTPUT.PUT_LINE('Average Cost per Credit: RWF ' || TO_CHAR(v_total_tuition / v_total_credits, 'FM999,999,999'));
                       
END;
/


-- ===========================================================
-- TASK E2: Department salary report (WHILE loop)
-- Student: Munyemana Umuhoza Delice Christella | ID: 28208
-- ===========================================================
-- This block uses a cursor to read every Computer Science employee and a WHILE loop that runs as long as a row is found.
--  For each employee,it adds to the total salary, counts the high earners (above 75,000)and low earners (below 65,000), and keeps track of the highest paid person.
--  After the loop it prints the report. The totals should match the Computer Science row of A1(a)
DECLARE
  CURSOR c_emp IS
    SELECT *
    FROM   employees
    WHERE  department = 'Computer Science';
  v_emp          employees%ROWTYPE;
  v_count        NUMBER := 0;
  v_total        NUMBER := 0;
  v_high         NUMBER := 0;
  v_low          NUMBER := 0;
  v_top_salary   employees.salary%TYPE := 0;
  v_top_name     VARCHAR2(101);
BEGIN
  OPEN c_emp;
  FETCH c_emp INTO v_emp;
  WHILE c_emp%FOUND LOOP
    v_count := v_count + 1;
    v_total := v_total + v_emp.salary;

    IF v_emp.salary > 75000 THEN
      v_high := v_high + 1;
    END IF;

    IF v_emp.salary < 65000 THEN
      v_low := v_low + 1;
    END IF;

    IF v_emp.salary > v_top_salary THEN
      v_top_salary := v_emp.salary;
      v_top_name   := v_emp.first_name || ' ' || v_emp.last_name;
    END IF;

    FETCH c_emp INTO v_emp;
  END LOOP;
  CLOSE c_emp;

  DBMS_OUTPUT.PUT_LINE('===== Computer Science Salary Report =====');
  DBMS_OUTPUT.PUT_LINE('Total Employees: ' || v_count);
  DBMS_OUTPUT.PUT_LINE('Total Salary Bill: RWF ' || TO_CHAR(v_total, 'FM999,999,999'));
  DBMS_OUTPUT.PUT_LINE('Average Salary: RWF ' ||  TO_CHAR(ROUND(v_total / v_count, 2), 'FM999,999,990.00'));                  
  DBMS_OUTPUT.PUT_LINE('High Earners (>75k): ' || v_high);
  DBMS_OUTPUT.PUT_LINE('Low Earners (<65k): ' || v_low);
  DBMS_OUTPUT.PUT_LINE('Highest Paid: ' || v_top_name || ' - RWF ' ||   TO_CHAR(v_top_salary, 'FM999,999,999'));                
  DBMS_OUTPUT.PUT_LINE('==========================================');
END;
/


-- ============================================================
-- TASK E3: Academic performance table (FOR loop)
-- Student: Munyemana Umuhoza Delice Christella | ID: 28208
-- ============================================================
-- This block uses a numeric FOR loop over student IDs 1001 to 1010.
-- For each student it fetches the name and GPA and counts the enrollments.
-- One CASE gives the performance label from the GPA and a second CASE gives the course load from the number of enrollments.
-- One formatted row is printed per student. After the loop it prints how many students were printed and how many fall in each label.
-- And for a student ID that does not exist is skipped.
DECLARE
  v_first_name  students.first_name%TYPE;
  v_last_name   students.last_name%TYPE;
  v_gpa         students.gpa%TYPE;
  v_enrollments NUMBER;
  v_label       VARCHAR2(20);
  v_load        VARCHAR2(20);
  v_printed     NUMBER := 0;
  v_summa       NUMBER := 0;
  v_magna       NUMBER := 0;
  v_cum         NUMBER := 0;
  v_satisfact   NUMBER := 0;
  v_probation   NUMBER := 0;
BEGIN
  FOR i IN 1001 .. 1010 LOOP
    BEGIN
      SELECT first_name, last_name, gpa
      INTO   v_first_name, v_last_name, v_gpa
      FROM   students
      WHERE  student_id = i;

      SELECT COUNT(*)
      INTO   v_enrollments
      FROM   enrollments
      WHERE  student_id = i;

      v_label := CASE
                   WHEN v_gpa >= 3.9 THEN 'Summa Cum Laude'
                   WHEN v_gpa >= 3.7 THEN 'Magna Cum Laude'
                   WHEN v_gpa >= 3.5 THEN 'Cum Laude'
                   WHEN v_gpa >= 3.0 THEN 'Satisfactory'
                   ELSE 'Probation'
                 END;

      v_load := CASE
                  WHEN v_enrollments <= 1 THEN 'Under-enrolled'
                  WHEN v_enrollments <= 3 THEN 'Normal Load'
                  ELSE 'Full Load'
                END;

      v_printed := v_printed + 1;

      CASE v_label
        WHEN 'Summa Cum Laude' THEN v_summa     := v_summa + 1;
        WHEN 'Magna Cum Laude' THEN v_magna     := v_magna + 1;
        WHEN 'Cum Laude'       THEN v_cum       := v_cum + 1;
        WHEN 'Satisfactory'    THEN v_satisfact := v_satisfact + 1;
        ELSE v_probation := v_probation + 1;
      END CASE;

      DBMS_OUTPUT.PUT_LINE('ID:' || i || ' | ' || RPAD(v_first_name || ' ' || v_last_name, 16) ||  ' | GPA:' || TO_CHAR(v_gpa, 'FM0.00') || ' | ' || RPAD(v_label, 16) ||   
                           ' | ' || v_load);
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        NULL;
    END;
  END LOOP;

  DBMS_OUTPUT.PUT_LINE('Students printed: ' || v_printed);
  DBMS_OUTPUT.PUT_LINE('Summa Cum Laude: ' || v_summa);
  DBMS_OUTPUT.PUT_LINE('Magna Cum Laude: ' || v_magna);
  DBMS_OUTPUT.PUT_LINE('Cum Laude: ' || v_cum);
  DBMS_OUTPUT.PUT_LINE('Satisfactory: ' || v_satisfact);
  DBMS_OUTPUT.PUT_LINE('Probation: ' || v_probation);
END;
/


-- ============================================================
-- TASK F1: Employee profile report (combined challenge)
-- Student: Munyemana Umuhoza Delice Christella | ID: 28208
-- ============================================================
-- This block builds a profile report for employee 5. It fetches the whole row with %ROWTYPE and works out the years of service from the hire date. 
-- IF / ELSIF / ELSE classifies the service: under 2 years is Probationary, 2 to 5 years is Confirmed and over 5 years is Senior Staff.
--  A CASE then gives a pay grade from 1 to 5 using these salary ranges: grade 1 is below 50,000, grade 2 is 50,000 to 64,999 grade 3 is 65,000 to 79,999,
--  grade 4 is 80,000 to 99,999 and grade 5 is 100,000 or more.
--  If the service is over 3 years and the salary is below 85,000, a raise of 10% is recommended and the proposed salary is printed, otherwise it says no raise is due.
--  A FOR loop over the employees of the same department counts the colleagues (withoutTom), finds the highest salary and counts the colleagues who earn more than Tom.
--  Finally the report is printed with thousands separators on the salaries.
DECLARE
  v_emp          employees%ROWTYPE;
  v_years        NUMBER;
  v_service      VARCHAR2(20);
  v_grade        NUMBER(1);
  v_raise_status VARCHAR2(30);
  v_proposed     NUMBER;
  v_colleagues   NUMBER := 0;
  v_max_salary   employees.salary%TYPE := 0;
  v_earn_more    NUMBER := 0;
BEGIN
  SELECT *
  INTO   v_emp
  FROM   employees
  WHERE  employee_id = 5;

  v_years := MONTHS_BETWEEN(SYSDATE, v_emp.hire_date) / 12;

  IF v_years < 2 THEN
    v_service := 'Probationary';
  ELSIF v_years <= 5 THEN
    v_service := 'Confirmed';
  ELSE
    v_service := 'Senior Staff';
  END IF;

  v_grade := CASE
               WHEN v_emp.salary < 50000  THEN 1
               WHEN v_emp.salary < 65000  THEN 2
               WHEN v_emp.salary < 80000  THEN 3
               WHEN v_emp.salary < 100000 THEN 4
               ELSE 5
             END;

  IF v_years > 3 AND v_emp.salary < 85000 THEN
    v_raise_status := 'Raise recommended';
    v_proposed     := v_emp.salary * 1.10;
  ELSE
    v_raise_status := 'No raise due';
    v_proposed     := v_emp.salary;
  END IF;

  v_max_salary := v_emp.salary;

  FOR r IN (SELECT employee_id, salary
            FROM   employees
            WHERE  department = v_emp.department) LOOP
    IF r.salary > v_max_salary THEN
      v_max_salary := r.salary;
    END IF;
    IF r.employee_id <> v_emp.employee_id THEN
      v_colleagues := v_colleagues + 1;
      IF r.salary > v_emp.salary THEN
        v_earn_more := v_earn_more + 1;
      END IF;
    END IF;
  END LOOP;

  DBMS_OUTPUT.PUT_LINE('========================================');
  DBMS_OUTPUT.PUT_LINE('        EMPLOYEE PROFILE REPORT');
  DBMS_OUTPUT.PUT_LINE('        AUCA Staff Records System');
  DBMS_OUTPUT.PUT_LINE('========================================');
  DBMS_OUTPUT.PUT_LINE('Employee: ' || v_emp.first_name || ' ' || v_emp.last_name || ' (ID: ' || v_emp.employee_id || ')');                    
  DBMS_OUTPUT.PUT_LINE('Department: ' || v_emp.department);
  DBMS_OUTPUT.PUT_LINE('Job Title: ' || v_emp.job_title);
  DBMS_OUTPUT.PUT_LINE('Hire Date: ' || TO_CHAR(v_emp.hire_date, 'DD-MON-YY') || ' | Years of Service: ' || TO_CHAR(v_years, 'FM990.0'));                     
  DBMS_OUTPUT.PUT_LINE('Service Status: ' || v_service);
  DBMS_OUTPUT.PUT_LINE('----------------------------------------');
  DBMS_OUTPUT.PUT_LINE('Salary: RWF ' || TRIM(TO_CHAR(v_emp.salary, '999,999')) ||  ' | Pay Grade: ' || v_grade);                    
  DBMS_OUTPUT.PUT_LINE('Raise Status: ' || v_raise_status);
  DBMS_OUTPUT.PUT_LINE('Proposed Salary: RWF ' || TRIM(TO_CHAR(v_proposed, '999,999')));
  DBMS_OUTPUT.PUT_LINE('----------------------------------------');
  DBMS_OUTPUT.PUT_LINE('Dept. Colleagues: ' || v_colleagues);
  DBMS_OUTPUT.PUT_LINE('Dept. Highest Salary: RWF ' || TRIM(TO_CHAR(v_max_salary, '999,999')));
  DBMS_OUTPUT.PUT_LINE('Colleagues Earning More: ' || v_earn_more);
  DBMS_OUTPUT.PUT_LINE('========================================');
END;
/


-- =============================================================
-- TASK G1: Computer Science salary figures in one SQL query
-- Student: Munyemana Umuhoza Delice Christella | ID: 28208
-- ==============================================================
-- This query gives the same figures as the E2 report in one step. 
-- It counts the Computer Science employees, adds up their salaries and finds the average.
-- COUNT with CASE counts the high earners (above 75,000) and the low earners (below 65,000).
-- KEEP (DENSE_RANK LAST) picks the name of the person with the highest salary, and MAX gives that salary.

SELECT COUNT(*) AS total_employees,
       SUM(salary) AS total_salary_bill, 
       ROUND(AVG(salary), 2) AS avg_salary,
       COUNT(CASE WHEN salary > 75000 THEN 1 END) AS high_earners,
       COUNT(CASE WHEN salary < 65000 THEN 1 END) AS low_earners,
       MAX(first_name || ' ' || last_name)
         KEEP (DENSE_RANK LAST ORDER BY salary) AS highest_paid_name,
       MAX(salary) AS highest_paid_salary
FROM   employees
WHERE  department = 'Computer Science';