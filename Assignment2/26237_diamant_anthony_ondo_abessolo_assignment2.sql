SET SERVEROUTPUT ON;

-- ===========================================
-- TASK A1(a): Department Salary Bill and Course Count
-- Student: Diamant Anthony ONDO ABESSOLO | ID: 26237
-- ===========================================
SELECT 
    d.department_name,
    d.location,
    COUNT(e.employee_id) AS num_employees,
    NVL(SUM(e.salary), 0) AS total_salary_bill,
    ROUND(NVL(AVG(e.salary), 0), 2) AS avg_salary,
    (
        SELECT COUNT(*)
        FROM courses c
        WHERE c.department = d.department_name
    ) AS num_courses
FROM departments d
LEFT JOIN employees e 
    ON e.department = d.department_name
GROUP BY 
    d.department_name, 
    d.location
ORDER BY 
    total_salary_bill DESC;


-- ===========================================
-- TASK A1(b): Over-Budget Departments Analysis
-- Student: Diamant Anthony ONDO ABESSOLO | ID: 26237
-- ===========================================
SELECT 
    d.department_name,
    d.budget,
    SUM(e.salary) AS total_salary_bill,
    (SUM(e.salary) - d.budget) AS over_budget_amount
FROM departments d
JOIN employees e 
    ON e.department = d.department_name
GROUP BY 
    d.department_name, 
    d.budget
HAVING 
    SUM(e.salary) > d.budget;

-- ===========================================
-- TASK B1: Variables and DBMS_OUTPUT
-- Student: Diamant Anthony ONDO ABESSOLO | ID: 26237
-- ===========================================
DECLARE
   v_course_name   VARCHAR2(100) := 'Database Management Systems';
   v_credits       NUMBER(1)     := 4;
   v_start_date    DATE          := DATE '2024-09-01';
   v_is_heavy      BOOLEAN       := (v_credits >= 3);
   v_heavy_str     VARCHAR2(5);
BEGIN
   IF v_is_heavy THEN
      v_heavy_str := 'TRUE';
   ELSE
      v_heavy_str := 'FALSE';
   END IF;

   DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_name);
   DBMS_OUTPUT.PUT_LINE('Credits: ' || v_credits);
   DBMS_OUTPUT.PUT_LINE('Semester Start: ' || TO_CHAR(v_start_date, 'DD-MON-YY'));
   DBMS_OUTPUT.PUT_LINE('Heavy Course: ' || v_heavy_str);
END;
/

-- ===========================================
-- TASK B2: %TYPE Variables and Conditional Check
-- Student: Diamant Anthony ONDO ABESSOLO | ID: 26237
-- ===========================================
DECLARE
   v_course_name   courses.course_name%TYPE;
   v_instructor    courses.instructor%TYPE;
   v_credits       courses.credits%TYPE;
   v_max_students  courses.max_students%TYPE;
BEGIN
   SELECT course_name, instructor, credits, max_students
   INTO v_course_name, v_instructor, v_credits, v_max_students
   FROM courses
   WHERE course_id = 110;

   DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_name);
   DBMS_OUTPUT.PUT_LINE('Instructor: ' || v_instructor);
   DBMS_OUTPUT.PUT_LINE('Credits: ' || v_credits);
   DBMS_OUTPUT.PUT_LINE('Max Seats: ' || v_max_students);

   IF v_max_students <= 25 THEN
      DBMS_OUTPUT.PUT_LINE('Limited seats available!');
   END IF;
END;
/


-- ===========================================
-- TASK B3: %ROWTYPE Record Variable and Hire Year Calculation
-- Student: Diamant Anthony ONDO ABESSOLO | ID: 26237
-- ===========================================
DECLARE
   v_emp          employees%ROWTYPE;
   v_hire_year    NUMBER;
   v_years_worked NUMBER;
BEGIN
   SELECT *
   INTO v_emp
   FROM employees
   WHERE employee_id = 22;

   v_hire_year    := EXTRACT(YEAR FROM v_emp.hire_date);
   v_years_worked := FLOOR(MONTHS_BETWEEN(SYSDATE, v_emp.hire_date) / 12);

   DBMS_OUTPUT.PUT_LINE('Full Name: ' || v_emp.first_name || ' ' || v_emp.last_name);
   DBMS_OUTPUT.PUT_LINE('Department: ' || v_emp.department);
   DBMS_OUTPUT.PUT_LINE('Salary: $' || TO_CHAR(v_emp.salary, '999,999.00'));
   DBMS_OUTPUT.PUT_LINE('Hire Year: ' || v_hire_year);
   DBMS_OUTPUT.PUT_LINE('Years Worked: ' || v_years_worked || ' complete years');
END;
/






-- ===========================================
-- TASK C1: Employee Commission Checker
-- Student: Diamant Anthony ONDO ABESSOLO | ID: 26237
-- ===========================================
DECLARE
   v_emp               employees%ROWTYPE;
   v_total_potential   NUMBER(12,2);
BEGIN
   SELECT *
   INTO v_emp
   FROM employees
   WHERE employee_id = 1;

   -- Calculate total potential earnings: salary + (salary * NVL(commission_pct, 0))
   v_total_potential := v_emp.salary + (v_emp.salary * NVL(v_emp.commission_pct, 0));

   -- Commission and Salary Classification
   IF v_emp.commission_pct IS NOT NULL AND v_emp.salary > 80000 THEN
      DBMS_OUTPUT.PUT_LINE('High-value manager with commission');
   ELSIF v_emp.commission_pct IS NOT NULL AND v_emp.salary <= 80000 THEN
      DBMS_OUTPUT.PUT_LINE('Manager with commission, standard tier');
   ELSIF v_emp.commission_pct IS NULL AND v_emp.salary > 90000 THEN
      DBMS_OUTPUT.PUT_LINE('Senior employee, consider adding a commission incentive');
   ELSE
      DBMS_OUTPUT.PUT_LINE('Standard employee profile');
   END IF;

   DBMS_OUTPUT.PUT_LINE('Employee: ' || v_emp.first_name || ' ' || v_emp.last_name);
   DBMS_OUTPUT.PUT_LINE('Salary: $' || TO_CHAR(v_emp.salary, '999,999.00'));
   DBMS_OUTPUT.PUT_LINE('Total Potential Earnings: $' || TO_CHAR(v_total_potential, '999,999.00'));
END;
/





-- ===========================================
-- TASK C2: Course Availability Check
-- Student: Diamant Anthony ONDO ABESSOLO | ID: 26237
-- ===========================================
DECLARE
   v_course_name   courses.course_name%TYPE;
   v_max_students  courses.max_students%TYPE;
   v_enrolled      NUMBER;
   v_status        VARCHAR2(100);
BEGIN

   SELECT course_name, max_students
   INTO v_course_name, v_max_students
   FROM courses
   WHERE course_id = 103;

   SELECT COUNT(*)
   INTO v_enrolled
   FROM enrollments
   WHERE course_id = 103;

   IF v_enrolled < (v_max_students * 0.5) THEN
      v_status := 'Open, plenty of seats available';
   ELSIF v_enrolled >= (v_max_students * 0.5) AND v_enrolled <= (v_max_students * 0.8) THEN
      v_status := 'Filling up, limited seats';
   ELSIF v_enrolled > (v_max_students * 0.8) AND v_enrolled < v_max_students THEN
      v_status := 'Almost full, enroll soon';
   ELSE
      v_status := 'FULL, enrollment closed';
   END IF;

   DBMS_OUTPUT.PUT_LINE('Course Name: ' || v_course_name);
   DBMS_OUTPUT.PUT_LINE('Maximum Capacity: ' || v_max_students);
   DBMS_OUTPUT.PUT_LINE('Current Enrollment: ' || v_enrolled);
   DBMS_OUTPUT.PUT_LINE('Availability Status: ' || v_status);
END;
/




-- ===========================================
-- TASK C3: Student Age Check
-- Student: Diamant Anthony ONDO ABESSOLO | ID: 26237
-- ===========================================
DECLARE
   v_student          students%ROWTYPE;
   v_age              NUMBER;
   v_enrollment_year  NUMBER;
BEGIN
   SELECT *
   INTO v_student
   FROM students
   WHERE student_id = 1020;


   v_age := TRUNC(MONTHS_BETWEEN(SYSDATE, v_student.date_of_birth) / 12);
   v_enrollment_year := EXTRACT(YEAR FROM v_student.enrollment_date);

   DBMS_OUTPUT.PUT_LINE('Student Name: ' || v_student.first_name || ' ' || v_student.last_name);
   DBMS_OUTPUT.PUT_LINE('Age: ' || v_age || ' years old');


   IF v_age < 18 THEN
      DBMS_OUTPUT.PUT_LINE('Minor student, parental consent required');
   ELSIF v_age BETWEEN 18 AND 25 THEN
      DBMS_OUTPUT.PUT_LINE('Traditional student age');
   ELSE
      DBMS_OUTPUT.PUT_LINE('Mature student, eligible for the evening program');
   END IF;


   IF v_enrollment_year = 2023 THEN
      DBMS_OUTPUT.PUT_LINE('First-year cohort (2023)');
   ELSE
      DBMS_OUTPUT.PUT_LINE('Joined in ' || v_enrollment_year);
   END IF;
END;
/





-- ===========================================
-- TASK D1: Score to Grade Conversion
-- Student: Diamant Anthony ONDO ABESSOLO | ID: 26237
-- ===========================================
DECLARE
   v_enrollment_id  enrollments.enrollment_id%TYPE := 321;
   v_score          enrollments.score%TYPE;
   v_stored_grade   enrollments.grade%TYPE;
   v_computed_grade VARCHAR2(20);
BEGIN
   SELECT score, grade
   INTO v_score, v_stored_grade
   FROM enrollments
   WHERE enrollment_id = v_enrollment_id;

   CASE
      WHEN v_score IS NULL THEN
         v_computed_grade := 'Not yet graded';
      WHEN v_score >= 90 THEN
         v_computed_grade := 'A';
      WHEN v_score >= 80 AND v_score < 90 THEN
         v_computed_grade := 'B';
      WHEN v_score >= 70 AND v_score < 80 THEN
         v_computed_grade := 'C';
      WHEN v_score >= 60 AND v_score < 70 THEN
         v_computed_grade := 'D';
      ELSE
         v_computed_grade := 'F';
   END CASE;

   DBMS_OUTPUT.PUT_LINE('Enrollment ID: ' || v_enrollment_id);
   DBMS_OUTPUT.PUT_LINE('Stored Score: ' || NVL(TO_CHAR(v_score, '990.00'), 'NULL'));
   DBMS_OUTPUT.PUT_LINE('Stored Grade: ' || NVL(v_stored_grade, 'NULL'));
   DBMS_OUTPUT.PUT_LINE('Computed Grade: ' || v_computed_grade);

   IF NVL(v_stored_grade, 'N/A') = v_computed_grade THEN
      DBMS_OUTPUT.PUT_LINE('Grade match: YES');
   ELSE
      DBMS_OUTPUT.PUT_LINE('Grade match: NO (stored ' || NVL(v_stored_grade, 'NULL') || ', computed ' || v_computed_grade || ')');
   END IF;

EXCEPTION
   WHEN NO_DATA_FOUND THEN
      DBMS_OUTPUT.PUT_LINE('Error: Enrollment ID ' || v_enrollment_id || ' does not exist in the database.');
END;
/






-- ===========================================
-- TASK D2: Department Building Codes
-- Student: Diamant Anthony ONDO ABESSOLO | ID: 26237
-- ===========================================
DECLARE
   v_dept           departments%ROWTYPE;
   v_building_code  VARCHAR2(50);
   v_budget_status  VARCHAR2(30);
BEGIN
   SELECT *
   INTO v_dept
   FROM departments
   WHERE department_name = 'Computer Science';

   -- Simple CASE statement on department_name
   CASE v_dept.department_name
      WHEN 'Computer Science' THEN v_building_code := 'BLD-CS | ICT Wing';
      WHEN 'Mathematics'      THEN v_building_code := 'BLD-MT | Science Wing';
      WHEN 'Business'         THEN v_building_code := 'BLD-BS | Commerce Wing';
      WHEN 'Engineering'      THEN v_building_code := 'BLD-EN | Technical Wing';
      WHEN 'Psychology'       THEN v_building_code := 'BLD-PS | Humanities Wing';
      ELSE                         v_building_code := 'BLD-GN | General Wing';
   END CASE;

   -- Inline CASE expression for Budget Status
   v_budget_status := CASE
                         WHEN v_dept.budget > 600000 THEN 'Well Funded'
                         WHEN v_dept.budget BETWEEN 400000 AND 600000 THEN 'Adequately Funded'
                         ELSE 'Underfunded'
                      END;

   DBMS_OUTPUT.PUT_LINE('Department: ' || v_dept.department_name);
   DBMS_OUTPUT.PUT_LINE('Building Code: ' || v_building_code);
   DBMS_OUTPUT.PUT_LINE('Budget: $' || TO_CHAR(v_dept.budget, '999,999,999.00'));
   DBMS_OUTPUT.PUT_LINE('Budget Status: ' || v_budget_status);
END;
/





-- ===========================================
-- TASK D3: Job Title Rank
-- Student: Diamant Anthony ONDO ABESSOLO | ID: 26237
-- ===========================================
DECLARE
   v_emp        employees%ROWTYPE;
   v_rank_num   NUMBER(1);
   v_rank_title VARCHAR2(50);
BEGIN
   SELECT *
   INTO v_emp
   FROM employees
   WHERE employee_id = 14;

   CASE
      WHEN v_emp.job_title = 'Full Professor' THEN
         v_rank_num := 1;
         v_rank_title := 'Senior Academic';
      WHEN v_emp.job_title = 'Associate Professor' THEN
         v_rank_num := 2;
         v_rank_title := 'Mid Academic';
      WHEN v_emp.job_title = 'Assistant Professor' THEN
         v_rank_num := 3;
         v_rank_title := 'Junior Academic';
      WHEN v_emp.job_title LIKE '%Developer%' OR v_emp.job_title LIKE '%Engineer%' THEN
         v_rank_num := 4;
         v_rank_title := 'Technical Staff';
      WHEN v_emp.job_title LIKE '%Admin%' OR v_emp.job_title LIKE '%Coordinator%' THEN
         v_rank_num := 5;
         v_rank_title := 'Administrative Staff';
      ELSE
         v_rank_num := 6;
         v_rank_title := 'General Staff';
   END CASE;

   DBMS_OUTPUT.PUT_LINE('Employee Name: ' || v_emp.first_name || ' ' || v_emp.last_name);
   DBMS_OUTPUT.PUT_LINE('Job Title: ' || v_emp.job_title);
   DBMS_OUTPUT.PUT_LINE('Rank Number: ' || v_rank_num);
   DBMS_OUTPUT.PUT_LINE('Rank Title: ' || v_rank_title);
   DBMS_OUTPUT.PUT_LINE('Salary: $' || TO_CHAR(v_emp.salary, '999,999.00'));

   -- Promotion check
   IF v_rank_num <= 2 AND v_emp.salary < 100000 THEN
      DBMS_OUTPUT.PUT_LINE('Promotion status: Promotion eligible');
   ELSE
      DBMS_OUTPUT.PUT_LINE('Promotion status: Not eligible for promotion yet');
   END IF;
END;
/






-- ===========================================
-- TASK E1: Basic LOOP - Tuition Fee Calculator
-- Student: Diamant Anthony ONDO ABESSOLO | ID: 26237
-- ===========================================
DECLARE
   v_course_id     courses.course_id%TYPE := 101;
   v_course_name   courses.course_name%TYPE;
   v_credits       courses.credits%TYPE;
   v_total_credits NUMBER := 0;
   v_total_tuition NUMBER := 0;
   c_fee_per_credit CONSTANT NUMBER := 150000;
BEGIN
   LOOP
      
      BEGIN
         SELECT course_name, credits
         INTO v_course_name, v_credits
         FROM courses
         WHERE course_id = v_course_id;

         v_total_credits := v_total_credits + v_credits;
         v_total_tuition := v_total_tuition + (v_credits * c_fee_per_credit);

         DBMS_OUTPUT.PUT_LINE('Added: ' || v_course_name || ' (' || v_credits || ')' ||
                              ' | Total: ' || v_total_credits || ' credits' ||
                              ' | RWF ' || TO_CHAR(v_total_tuition, '999,999,999'));
      EXCEPTION
         WHEN NO_DATA_FOUND THEN
            NULL;
      END;

      EXIT WHEN v_total_credits >= 15;
      v_course_id := v_course_id + 1;
   END LOOP;

   DBMS_OUTPUT.PUT_LINE('--------------------------------------------------');
   DBMS_OUTPUT.PUT_LINE('Final Total Credits: ' || v_total_credits);
   DBMS_OUTPUT.PUT_LINE('Final Total Tuition: RWF ' || TO_CHAR(v_total_tuition, '999,999,999'));
   DBMS_OUTPUT.PUT_LINE('Average Cost per Credit: RWF ' || TO_CHAR(v_total_tuition / v_total_credits, '999,999.00'));
END;
/





-- ===========================================
-- TASK E2: WHILE Loop - Department Salary Report
-- Student: Diamant Anthony ONDO ABESSOLO | ID: 26237
-- ===========================================
DECLARE
   CURSOR c_cs_emps IS
      SELECT first_name, last_name, salary
      FROM employees
      WHERE department = 'Computer Science';

   v_emp_rec      c_cs_emps%ROWTYPE;
   v_count        NUMBER := 0;
   v_total_salary NUMBER := 0;
   v_avg_salary   NUMBER := 0;
   v_high_earners NUMBER := 0;
   v_low_earners  NUMBER := 0;
   
   v_highest_name VARCHAR2(100) := 'None';
   v_highest_sal  NUMBER := 0;
BEGIN
   OPEN c_cs_emps;
   FETCH c_cs_emps INTO v_emp_rec;

   WHILE c_cs_emps%FOUND LOOP
      v_count        := v_count + 1;
      v_total_salary := v_total_salary + v_emp_rec.salary;


      IF v_emp_rec.salary > 75000 THEN
         v_high_earners := v_high_earners + 1;
      ELSIF v_emp_rec.salary < 65000 THEN
         v_low_earners := v_low_earners + 1;
      END IF;


      IF v_emp_rec.salary > v_highest_sal THEN
         v_highest_sal  := v_emp_rec.salary;
         v_highest_name := v_emp_rec.first_name || ' ' || v_emp_rec.last_name;
      END IF;

      FETCH c_cs_emps INTO v_emp_rec;
   END LOOP;
   CLOSE c_cs_emps;

   IF v_count > 0 THEN
      v_avg_salary := v_total_salary / v_count;
   END IF;

   DBMS_OUTPUT.PUT_LINE('===== Computer Science Salary Report =====');
   DBMS_OUTPUT.PUT_LINE('Total Employees: ' || v_count);
   DBMS_OUTPUT.PUT_LINE('Total Salary Bill: RWF ' || TO_CHAR(v_total_salary, '999,999,999'));
   DBMS_OUTPUT.PUT_LINE('Average Salary: RWF ' || TO_CHAR(v_avg_salary, '999,999.00'));
   DBMS_OUTPUT.PUT_LINE('High Earners (>75k): ' || v_high_earners);
   DBMS_OUTPUT.PUT_LINE('Low Earners (<65k): ' || v_low_earners);
   DBMS_OUTPUT.PUT_LINE('Highest Paid: ' || v_highest_name || ' - RWF ' || TO_CHAR(v_highest_sal, '999,999'));
   DBMS_OUTPUT.PUT_LINE('==========================================');
END;
/




-- ===========================================
-- TASK E3: FOR Loop - Academic Performance Table
-- Student: Diamant Anthony ONDO ABESSOLO | ID: 26237
-- ===========================================
DECLARE
   v_first_name     students.first_name%TYPE;
   v_last_name      students.last_name%TYPE;
   v_gpa            students.gpa%TYPE;
   v_enrollments    NUMBER;
   v_perf_label     VARCHAR2(30);
   v_load_label     VARCHAR2(30);

   -- Counters
   v_total_students NUMBER := 0;
   v_cnt_summa      NUMBER := 0;
   v_cnt_magna      NUMBER := 0;
   v_cnt_cum        NUMBER := 0;
   v_cnt_satis      NUMBER := 0;
   v_cnt_prob       NUMBER := 0;
BEGIN
   FOR i IN 1001..1010 LOOP
      BEGIN
         SELECT first_name, last_name, gpa
         INTO v_first_name, v_last_name, v_gpa
         FROM students
         WHERE student_id = i;

         SELECT COUNT(*)
         INTO v_enrollments
         FROM enrollments
         WHERE student_id = i;

         v_total_students := v_total_students + 1;

         
         CASE
            WHEN v_gpa >= 3.9 THEN
               v_perf_label := 'Summa Cum Laude';
               v_cnt_summa  := v_cnt_summa + 1;
            WHEN v_gpa >= 3.7 AND v_gpa < 3.9 THEN
               v_perf_label := 'Magna Cum Laude';
               v_cnt_magna  := v_cnt_magna + 1;
            WHEN v_gpa >= 3.5 AND v_gpa < 3.7 THEN
               v_perf_label := 'Cum Laude';
               v_cnt_cum    := v_cnt_cum + 1;
            WHEN v_gpa >= 3.0 AND v_gpa < 3.5 THEN
               v_perf_label := 'Satisfactory';
               v_cnt_satis  := v_cnt_satis + 1;
            ELSE
               v_perf_label := 'Probation';
               v_cnt_prob   := v_cnt_prob + 1;
         END CASE;

         CASE
            WHEN v_enrollments <= 1 THEN
               v_load_label := 'Under-enrolled';
            WHEN v_enrollments BETWEEN 2 AND 3 THEN
               v_load_label := 'Normal Load';
            ELSE
               v_load_label := 'Full Load';
         END CASE;


         DBMS_OUTPUT.PUT_LINE(
            'ID:' || i ||
            ' | ' || RPAD(v_first_name || ' ' || v_last_name, 18) ||
            ' | GPA:' || TO_CHAR(v_gpa, '0.0') ||
            ' | ' || RPAD(v_perf_label, 18) ||
            ' | ' || v_load_label
         );

      EXCEPTION
         WHEN NO_DATA_FOUND THEN
            NULL;
      END;
   END LOOP;

   DBMS_OUTPUT.PUT_LINE('--------------------------------------------------');
   DBMS_OUTPUT.PUT_LINE('Total Students Printed: ' || v_total_students);
   DBMS_OUTPUT.PUT_LINE('Performance Summary:');
   DBMS_OUTPUT.PUT_LINE('  - Summa Cum Laude: ' || v_cnt_summa);
   DBMS_OUTPUT.PUT_LINE('  - Magna Cum Laude: ' || v_cnt_magna);
   DBMS_OUTPUT.PUT_LINE('  - Cum Laude:       ' || v_cnt_cum);
   DBMS_OUTPUT.PUT_LINE('  - Satisfactory:    ' || v_cnt_satis);
   DBMS_OUTPUT.PUT_LINE('  - Probation:       ' || v_cnt_prob);
END;
/




-- ===========================================
-- TASK F1: Combined Challenge - Employee Profile Report
-- Student: Diamant Anthony ONDO ABESSOLO | ID: 26237
-- ===========================================
DECLARE

   v_emp            employees%ROWTYPE;
   v_years_service  NUMBER(4,1);
   v_service_status VARCHAR2(30);


   v_pay_grade      NUMBER(1);
   v_raise_status   VARCHAR2(30);
   v_proposed_sal   NUMBER(12,2) := 0;


   v_dept_colleagues NUMBER := 0;
   v_highest_sal    NUMBER := 0;
   v_earn_more_cnt  NUMBER := 0;

BEGIN

   SELECT *
   INTO v_emp
   FROM employees
   WHERE employee_id = 5;


   v_years_service := ROUND(MONTHS_BETWEEN(SYSDATE, v_emp.hire_date) / 12, 1);


   IF v_years_service < 2 THEN
      v_service_status := 'Probationary';
   ELSIF v_years_service BETWEEN 2 AND 5 THEN
      v_service_status := 'Confirmed';
   ELSE
      v_service_status := 'Senior Staff';
   END IF;



   CASE
      WHEN v_emp.salary < 50000 THEN
         v_pay_grade := 1;
      WHEN v_emp.salary BETWEEN 50000 AND 69999 THEN
         v_pay_grade := 2;
      WHEN v_emp.salary BETWEEN 70000 AND 89999 THEN
         v_pay_grade := 3;
      WHEN v_emp.salary BETWEEN 90000 AND 109999 THEN
         v_pay_grade := 4;
      ELSE
         v_pay_grade := 5;
   END CASE;


   IF v_years_service > 3 AND v_emp.salary < 85000 THEN
      v_raise_status := 'Raise recommended';
      v_proposed_sal := v_emp.salary * 1.10;
   ELSE
      v_raise_status := 'No raise due';
      v_proposed_sal := v_emp.salary;
   END IF;


   FOR r_colleague IN (
      SELECT employee_id, salary
      FROM employees
      WHERE department = v_emp.department
   ) LOOP

      IF r_colleague.salary > v_highest_sal THEN
         v_highest_sal := r_colleague.salary;
      END IF;


      IF r_colleague.employee_id != v_emp.employee_id THEN
         v_dept_colleagues := v_dept_colleagues + 1;

         IF r_colleague.salary > v_emp.salary THEN
            v_earn_more_cnt := v_earn_more_cnt + 1;
         END IF;
      END IF;
   END LOOP;


   DBMS_OUTPUT.PUT_LINE('========================================');
   DBMS_OUTPUT.PUT_LINE('EMPLOYEE PROFILE REPORT');
   DBMS_OUTPUT.PUT_LINE('AUCA Staff Records System');
   DBMS_OUTPUT.PUT_LINE('========================================');
   DBMS_OUTPUT.PUT_LINE('Employee: ' || v_emp.first_name || ' ' || v_emp.last_name || ' (ID: ' || v_emp.employee_id || ')');
   DBMS_OUTPUT.PUT_LINE('Department: ' || v_emp.department);
   DBMS_OUTPUT.PUT_LINE('Job Title: ' || v_emp.job_title);
   DBMS_OUTPUT.PUT_LINE('Hire Date: ' || TO_CHAR(v_emp.hire_date, 'DD-MON-YY') || ' | Years of Service: ' || v_years_service);
   DBMS_OUTPUT.PUT_LINE('Service Status: ' || v_service_status);
   DBMS_OUTPUT.PUT_LINE('----------------------------------------');
   DBMS_OUTPUT.PUT_LINE('Salary: RWF ' || TRIM(TO_CHAR(v_emp.salary, '999,999,999')) || ' | Pay Grade: ' || v_pay_grade);
   DBMS_OUTPUT.PUT_LINE('Raise Status: ' || v_raise_status);
   DBMS_OUTPUT.PUT_LINE('Proposed Salary: RWF ' || TRIM(TO_CHAR(v_proposed_sal, '999,999,999')));
   DBMS_OUTPUT.PUT_LINE('----------------------------------------');
   DBMS_OUTPUT.PUT_LINE('Dept. Colleagues: ' || v_dept_colleagues);
   DBMS_OUTPUT.PUT_LINE('Dept. Highest Salary: RWF ' || TRIM(TO_CHAR(v_highest_sal, '999,999,999')));
   DBMS_OUTPUT.PUT_LINE('Colleagues Earning More: ' || v_earn_more_cnt);
   DBMS_OUTPUT.PUT_LINE('========================================');

EXCEPTION
   WHEN NO_DATA_FOUND THEN
      DBMS_OUTPUT.PUT_LINE('Error: Employee ID 5 not found in the database.');
END;
/


-- ===========================================
-- TASK G1: Computer Science Department Summary (Plain SQL)
-- Student: Diamant Anthony ONDO ABESSOLO | ID: 26237
-- ===========================================
SELECT 
    COUNT(*) AS total_employees,
    SUM(salary) AS total_salary_bill,
    ROUND(AVG(salary), 2) AS avg_salary,
    COUNT(CASE WHEN salary > 75000 THEN 1 END) AS high_earners,
    COUNT(CASE WHEN salary < 65000 THEN 1 END) AS low_earners,
    MAX(first_name || ' ' || last_name) KEEP (DENSE_RANK FIRST ORDER BY salary DESC) AS highest_paid_name,
    MAX(salary) AS highest_salary
FROM employees
WHERE department = 'Computer Science';

