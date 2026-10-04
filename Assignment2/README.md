# Assignment 2: PL/SQL Fundamentals (Variables, Conditions and Loops)

**Student Name**: Dufitimana Arsene Johnkelly  
**Student ID**: 20251SEN009  
**Branch Name**: `20251SEN009_Dufitimana_Arsene_Johnkelly_Assignment2`  
**Course**: INSY 8311 – Database Development with PL/SQL   

---

## 1. Quick Guide: Running Queries in Oracle SQL Developer GUI

Follow these simple steps to run queries and PL/SQL blocks one by one using the Oracle SQL Developer graphical interface:

### Step 1: Connect to Database
1. Launch **Oracle SQL Developer**.
2. In the Connections panel on the left, open your connection to `XEPDB1` as user `LECTURER` (`localhost:1521/xepdb1`).

### Step 2: Open the SQL File
1. In the top toolbar, go to **File** &rarr; **Open File...**
2. Browse and select:  
   `Assignment2/20251SEN009_Dufitimana_Arsene_Johnkelly_Assignment2.sql`
3. A SQL Worksheet tab will open.

### Step 3: Enable Output Window (One-Time Setup)
1. In SQL Developer top menu, navigate to **View** &rarr; **Dbms Output**.
2. In the **Dbms Output** window that opens at the bottom, click the green **`+`** (Enable DBMS Output) icon and select your `LECTURER` connection.
3. In your worksheet, execute the command:
   ```sql
   SET SERVEROUTPUT ON;
   ```

### Step 4: Run Queries & PL/SQL Blocks One by One
1. **Plain SQL queries (Sections A & G)**: Place your cursor anywhere inside the SQL statement and press **`Ctrl + Enter`** (or click the green **Run Statement ▶️** button). The query results will appear in the **Query Result** grid.
2. **PL/SQL Anonymous Blocks (Sections B through F)**: Highlight the entire block from `DECLARE` (or `BEGIN`) down to the trailing slash `/`, then press **`Ctrl + Enter`** (or **`F5`** to Run Script). The output messages will display immediately in the **Dbms Output** tab.

---

## 2. Query Breakdown, Expected Results & Verification

### SECTION A: SQL Recap (Plain SQL)

#### Task A1(a): Multi-Department Statistics
* **SQL Query**:
  ```sql
  SELECT 
      d.department_name,
      d.location,
      COUNT(e.employee_id) AS num_employees,
      NVL(SUM(e.salary), 0) AS total_salary_bill,
      NVL(ROUND(AVG(e.salary), 2), 0) AS avg_salary,
      (
          SELECT COUNT(*)
          FROM courses c
          WHERE c.department = d.department_name
      ) AS num_courses
  FROM departments d
  LEFT JOIN employees e ON d.department_name = e.department
  GROUP BY d.department_id, d.department_name, d.location
  ORDER BY total_salary_bill DESC;
  ```
* **Query Breakdown**:
  * Employs `LEFT JOIN` on `EMPLOYEES` to retain departments with no staff (e.g. English).
  * Uses `NVL()` to display `0` for departments with null salary aggregates.
  * Uses an isolated correlated scalar subquery for `num_courses` to prevent a Cartesian product between employees and courses.
* **Expected Result**: 6 rows returned:
  * Computer Science: 15 employees, RWF 1,082,000.00 total salary, RWF 72,133.33 avg salary, 10 courses.
  * Business: 9 employees, RWF 517,000.00 total salary, RWF 57,444.44 avg salary, 1 course.
  * Engineering: 6 employees, RWF 418,000.00 total salary, RWF 69,666.67 avg salary, 0 courses.
  * Psychology: 5 employees, RWF 335,000.00 total salary, RWF 67,000.00 avg salary, 1 course.
  * Mathematics: 4 employees, RWF 330,000.00 total salary, RWF 82,500.00 avg salary, 2 courses.
  * English: 0 employees, RWF 0.00 total salary, RWF 0.00 avg salary, 1 course.
* **Why Direct Multi-Joining Causes Wrong Counts**:
  * If `EMPLOYEES` and `COURSES` are both joined in the `FROM` clause, each employee record pairs with every course record for that department. For Computer Science (15 employees and 10 courses), this produces 150 rows. That inflates the employee count by 10x and multiplies the salary sum by 10x. The correlated subquery isolates the course count, ensuring perfect accuracy.

---

#### Task A1(b): Over-Budget Departments Filter
* **SQL Query**:
  ```sql
  SELECT 
      d.department_name,
      d.budget,
      SUM(e.salary) AS total_salary_bill,
      (SUM(e.salary) - d.budget) AS amount_over_budget
  FROM departments d
  JOIN employees e ON d.department_name = e.department
  GROUP BY d.department_id, d.department_name, d.budget
  HAVING SUM(e.salary) > d.budget;
  ```
* **Query Breakdown**: Aggregates salary expenditure per department and applies `HAVING SUM(e.salary) > d.budget` to filter out departments exceeding their allocated operational budget.
* **Expected Result**: 1 row returned:
  * Computer Science: Budget RWF 750,000.00 | Total Salary: RWF 1,082,000.00 | Amount Over Budget: RWF 332,000.00.

---

### SECTION B: Variables, %TYPE, %ROWTYPE and DBMS_OUTPUT

#### Task B1: Variables and DBMS_OUTPUT
* **PL/SQL Block**:
  ```sql
  DECLARE
      v_course_name    VARCHAR2(100);
      v_credits        NUMBER(1);
      v_semester_start DATE := DATE '2024-09-01';
      v_is_heavy       BOOLEAN;
      v_heavy_text     VARCHAR2(10);
  BEGIN
      SELECT course_name, credits
      INTO v_course_name, v_credits
      FROM courses
      WHERE course_name = 'Database Management Systems';

      v_is_heavy := (v_credits >= 3);

      IF v_is_heavy THEN
          v_heavy_text := 'TRUE';
      ELSE
          v_heavy_text := 'FALSE';
      END IF;

      DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_name);
      DBMS_OUTPUT.PUT_LINE('Credits: ' || v_credits);
      DBMS_OUTPUT.PUT_LINE('Semester Start: ' || TO_CHAR(v_semester_start, 'DD-MON-YY'));
      DBMS_OUTPUT.PUT_LINE('Heavy Course: ' || v_heavy_text);
  END;
  /
  ```
* **Query Breakdown**: Queries course details dynamically from the database, evaluates a BOOLEAN expression (`credits >= 3`), and converts it to text for display via `DBMS_OUTPUT.PUT_LINE`.
* **Expected Output**:
  ```text
  Course: Database Management Systems
  Credits: 4
  Semester Start: 01-SEP-24
  Heavy Course: TRUE
  ```

---

#### Task B2: SELECT INTO with %TYPE Anchoring
* **PL/SQL Block**:
  ```sql
  DECLARE
      v_course_name  courses.course_name%TYPE;
      v_instructor   courses.instructor%TYPE;
      v_credits      courses.credits%TYPE;
      v_max_students courses.max_students%TYPE;
  BEGIN
      SELECT course_name, instructor, credits, max_students
      INTO v_course_name, v_instructor, v_credits, v_max_students
      FROM courses
      WHERE course_id = 110;

      DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_name);
      DBMS_OUTPUT.PUT_LINE('Instructor: ' || v_instructor);
      DBMS_OUTPUT.PUT_LINE('Credits: ' || v_credits);
      DBMS_OUTPUT.PUT_LINE('Max Students: ' || v_max_students);

      IF v_max_students <= 25 THEN
          DBMS_OUTPUT.PUT_LINE('Limited seats available!');
      END IF;
  END;
  /
  ```
* **Query Breakdown**: Uses `%TYPE` attribute to dynamically inherit column data types from the database schema, fetching details for Machine Learning (`course_id = 110`).
* **Expected Output**:
  ```text
  Course: Machine Learning
  Instructor: Dr. Thomas
  Credits: 4
  Max Students: 20
  Limited seats available!
  ```

---

#### Task B3: Record %ROWTYPE and Years of Service
* **PL/SQL Block**:
  ```sql
  DECLARE
      v_emp   employees%ROWTYPE;
      v_years NUMBER;
  BEGIN
      SELECT *
      INTO v_emp
      FROM employees
      WHERE employee_id = 22;

      v_years := TRUNC(MONTHS_BETWEEN(SYSDATE, v_emp.hire_date) / 12);

      DBMS_OUTPUT.PUT_LINE('Employee: ' || v_emp.first_name || ' ' || v_emp.last_name);
      DBMS_OUTPUT.PUT_LINE('Department: ' || v_emp.department);
      DBMS_OUTPUT.PUT_LINE('Salary: RWF ' || TO_CHAR(v_emp.salary, 'FM999,999,990.00'));
      DBMS_OUTPUT.PUT_LINE('Hire Year: ' || EXTRACT(YEAR FROM v_emp.hire_date));
      DBMS_OUTPUT.PUT_LINE('Years of Service: ' || v_years || ' complete years');
  END;
  /
  ```
* **Query Breakdown**: Captures an entire database row into a composite record using `employees%ROWTYPE` and computes completed service years using `MONTHS_BETWEEN`.
* **Expected Output**:
  ```text
  Employee: Amy Professor
  Department: Computer Science
  Salary: RWF 102,000.00
  Hire Year: 2014
  Years of Service: 12 complete years
  ```

---

### SECTION C: IF / ELSIF / ELSE Conditions

#### Task C1: Employee Commission Checker
* **PL/SQL Block**:
  ```sql
  DECLARE
      v_first_name     employees.first_name%TYPE;
      v_last_name      employees.last_name%TYPE;
      v_salary         employees.salary%TYPE;
      v_commission_pct employees.commission_pct%TYPE;
      v_total_earnings NUMBER;
      v_status_msg     VARCHAR2(100);
  BEGIN
      SELECT first_name, last_name, salary, commission_pct
      INTO v_first_name, v_last_name, v_salary, v_commission_pct
      FROM employees
      WHERE employee_id = 1;

      IF v_commission_pct IS NOT NULL AND v_salary > 80000 THEN
          v_status_msg := 'High-value manager with commission';
      ELSIF v_commission_pct IS NOT NULL AND v_salary <= 80000 THEN
          v_status_msg := 'Manager with commission, standard tier';
      ELSIF v_commission_pct IS NULL AND v_salary > 90000 THEN
          v_status_msg := 'Senior employee, consider adding a commission incentive';
      ELSE
          v_status_msg := 'Standard employee profile';
      END IF;

      v_total_earnings := v_salary + (v_salary * NVL(v_commission_pct, 0));

      DBMS_OUTPUT.PUT_LINE('Employee: ' || v_first_name || ' ' || v_last_name);
      DBMS_OUTPUT.PUT_LINE('Salary: RWF ' || TO_CHAR(v_salary, 'FM999,999,990.00'));
      DBMS_OUTPUT.PUT_LINE('Commission %: ' || NVL(TO_CHAR(v_commission_pct * 100), 'None'));
      DBMS_OUTPUT.PUT_LINE('Classification: ' || v_status_msg);
      DBMS_OUTPUT.PUT_LINE('Total Potential Earnings: RWF ' || TO_CHAR(v_total_earnings, 'FM999,999,990.00'));
  END;
  /
  ```
* **Expected Output**:
  ```text
  Employee: John Manager
  Salary: RWF 85,000.00
  Commission %: 5
  Classification: High-value manager with commission
  Total Potential Earnings: RWF 89,250.00
  ```

---

#### Task C2: Course Availability Check
* **PL/SQL Block**:
  ```sql
  DECLARE
      v_course_name  courses.course_name%TYPE;
      v_max_students courses.max_students%TYPE;
      v_enrolled     NUMBER;
      v_status       VARCHAR2(100);
  BEGIN
      SELECT course_name, max_students
      INTO v_course_name, v_max_students
      FROM courses
      WHERE course_id = 103;

      SELECT COUNT(*)
      INTO v_enrolled
      FROM enrollments
      WHERE course_id = 103;

      IF v_enrolled < v_max_students * 0.5 THEN
          v_status := 'Open, plenty of seats available';
      ELSIF v_enrolled >= v_max_students * 0.5 AND v_enrolled <= v_max_students * 0.8 THEN
          v_status := 'Filling up, limited seats';
      ELSIF v_enrolled > v_max_students * 0.8 AND v_enrolled < v_max_students THEN
          v_status := 'Almost full, enroll soon';
      ELSE
          v_status := 'FULL, enrollment closed';
      END IF;

      DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_name);
      DBMS_OUTPUT.PUT_LINE('Maximum Capacity: ' || v_max_students);
      DBMS_OUTPUT.PUT_LINE('Current Enrollment: ' || v_enrolled);
      DBMS_OUTPUT.PUT_LINE('Availability Status: ' || v_status);
  END;
  /
  ```
* **Expected Output**:
  ```text
  Course: PL/SQL Programming
  Maximum Capacity: 25
  Current Enrollment: 10
  Availability Status: Open, plenty of seats available
  ```

---

#### Task C3: Student Age and Cohort Check
* **PL/SQL Block**:
  ```sql
  DECLARE
      v_first_name      students.first_name%TYPE;
      v_last_name       students.last_name%TYPE;
      v_dob             students.date_of_birth%TYPE;
      v_enrollment_date students.enrollment_date%TYPE;
      v_age             NUMBER;
      v_enrollment_year NUMBER;
  BEGIN
      SELECT first_name, last_name, date_of_birth, enrollment_date
      INTO v_first_name, v_last_name, v_dob, v_enrollment_date
      FROM students
      WHERE student_id = 1020;

      v_age := TRUNC(MONTHS_BETWEEN(SYSDATE, v_dob) / 12);
      v_enrollment_year := EXTRACT(YEAR FROM v_enrollment_date);

      DBMS_OUTPUT.PUT_LINE('Student: ' || v_first_name || ' ' || v_last_name);
      DBMS_OUTPUT.PUT_LINE('Calculated Age: ' || v_age || ' years');

      IF v_age < 18 THEN
          DBMS_OUTPUT.PUT_LINE('Age Category: Minor student, parental consent required');
      ELSIF v_age >= 18 AND v_age <= 25 THEN
          DBMS_OUTPUT.PUT_LINE('Age Category: Traditional student age');
      ELSE
          DBMS_OUTPUT.PUT_LINE('Age Category: Mature student, eligible for the evening program');
      END IF;

      IF v_enrollment_year = 2023 THEN
          DBMS_OUTPUT.PUT_LINE('Cohort Note: First-year cohort (2023)');
      ELSE
          DBMS_OUTPUT.PUT_LINE('Cohort Note: Joined in ' || v_enrollment_year);
      END IF;
  END;
  /
  ```
* **Expected Output**:
  ```text
  Student: Tom Clark
  Calculated Age: 22 years
  Age Category: Traditional student age
  Cohort Note: Joined in 2024
  ```

---

### SECTION D: CASE Statements and Expressions

#### Task D1: Score to Grade Conversion
* **PL/SQL Block**:
  ```sql
  DECLARE
      v_enrollment_id  enrollments.enrollment_id%TYPE := 5;
      v_score          enrollments.score%TYPE;
      v_stored_grade   enrollments.grade%TYPE;
      v_computed_grade VARCHAR2(20);
      v_match_status   VARCHAR2(50);
  BEGIN
      SELECT score, grade
      INTO v_score, v_stored_grade
      FROM enrollments
      WHERE enrollment_id = v_enrollment_id;

      v_computed_grade := CASE
          WHEN v_score >= 90 THEN 'A'
          WHEN v_score >= 80 THEN 'B'
          WHEN v_score >= 70 THEN 'C'
          WHEN v_score >= 60 THEN 'D'
          WHEN v_score < 60  THEN 'F'
          ELSE 'Not yet graded'
      END;

      IF v_computed_grade = v_stored_grade THEN
          v_match_status := 'Grade match: YES';
      ELSE
          v_match_status := 'Grade match: NO (stored ' || NVL(v_stored_grade, 'NULL') || ', computed ' || v_computed_grade || ')';
      END IF;

      DBMS_OUTPUT.PUT_LINE('Enrollment ID: ' || v_enrollment_id);
      DBMS_OUTPUT.PUT_LINE('Score: ' || NVL(TO_CHAR(v_score), 'None'));
      DBMS_OUTPUT.PUT_LINE('Stored Grade: ' || NVL(v_stored_grade, 'None'));
      DBMS_OUTPUT.PUT_LINE('Computed Grade: ' || v_computed_grade);
      DBMS_OUTPUT.PUT_LINE(v_match_status);
  END;
  /
  ```
* **Expected Output**:
  ```text
  Enrollment ID: 5
  Score: 80
  Stored Grade: B
  Computed Grade: B
  Grade match: YES
  ```

---

#### Task D2: Department Building Codes
* **PL/SQL Block**:
  ```sql
  DECLARE
      v_dept_name     departments.department_name%TYPE;
      v_budget        departments.budget%TYPE;
      v_building_code VARCHAR2(60);
      v_budget_status VARCHAR2(30);
  BEGIN
      SELECT department_name, budget
      INTO v_dept_name, v_budget
      FROM departments
      WHERE department_name = 'Computer Science';

      v_building_code := CASE v_dept_name
          WHEN 'Computer Science'    THEN 'BLD-CS | ICT Wing'
          WHEN 'Mathematics'         THEN 'BLD-MT | Science Wing'
          WHEN 'Business'            THEN 'BLD-BS | Commerce Wing'
          WHEN 'Engineering'         THEN 'BLD-EN | Technical Wing'
          WHEN 'Psychology'          THEN 'BLD-PS | Humanities Wing'
          ELSE 'BLD-GN | General Wing'
      END;

      v_budget_status := CASE
          WHEN v_budget > 600000 THEN 'Well Funded'
          WHEN v_budget >= 400000 AND v_budget <= 600000 THEN 'Adequately Funded'
          ELSE 'Underfunded'
      END;

      DBMS_OUTPUT.PUT_LINE('Department: ' || v_dept_name);
      DBMS_OUTPUT.PUT_LINE('Building Code: ' || v_building_code);
      DBMS_OUTPUT.PUT_LINE('Budget: RWF ' || TO_CHAR(v_budget, 'FM999,999,990.00'));
      DBMS_OUTPUT.PUT_LINE('Budget Status: ' || v_budget_status);
  END;
  /
  ```
* **Expected Output**:
  ```text
  Department: Computer Science
  Building Code: BLD-CS | ICT Wing
  Budget: RWF 750,000.00
  Budget Status: Well Funded
  ```

---

#### Task D3: Job Title Rank
* **PL/SQL Block**:
  ```sql
  DECLARE
      v_first_name       employees.first_name%TYPE;
      v_last_name        employees.last_name%TYPE;
      v_job_title        employees.job_title%TYPE;
      v_salary           employees.salary%TYPE;
      v_rank_num         NUMBER;
      v_rank_title       VARCHAR2(50);
      v_promotion_status VARCHAR2(60);
  BEGIN
      SELECT first_name, last_name, job_title, salary
      INTO v_first_name, v_last_name, v_job_title, v_salary
      FROM employees
      WHERE employee_id = 14;

      CASE
          WHEN v_job_title = 'Full Professor' THEN
            v_rank_num := 1;
            v_rank_title := 'Senior Academic';
          WHEN v_job_title = 'Associate Professor' THEN
            v_rank_num := 2;
            v_rank_title := 'Mid Academic';
          WHEN v_job_title = 'Assistant Professor' THEN
            v_rank_num := 3;
            v_rank_title := 'Junior Academic';
          WHEN v_job_title LIKE '%Developer%' OR v_job_title LIKE '%Engineer%' THEN
            v_rank_num := 4;
            v_rank_title := 'Technical Staff';
          WHEN v_job_title LIKE '%Admin%' OR v_job_title LIKE '%Coordinator%' THEN
            v_rank_num := 5;
            v_rank_title := 'Administrative Staff';
          ELSE
            v_rank_num := 6;
            v_rank_title := 'General Staff';
      END CASE;

      IF v_rank_num <= 2 AND v_salary < 100000 THEN
          v_promotion_status := 'Promotion eligible';
      ELSE
          v_promotion_status := 'Not eligible for promotion yet';
      END IF;

      DBMS_OUTPUT.PUT_LINE('Employee: ' || v_first_name || ' ' || v_last_name);
      DBMS_OUTPUT.PUT_LINE('Job Title: ' || v_job_title);
      DBMS_OUTPUT.PUT_LINE('Rank Number: ' || v_rank_num);
      DBMS_OUTPUT.PUT_LINE('Rank Title: ' || v_rank_title);
      DBMS_OUTPUT.PUT_LINE('Salary: RWF ' || TO_CHAR(v_salary, 'FM999,999,990.00'));
      DBMS_OUTPUT.PUT_LINE('Promotion Status: ' || v_promotion_status);
  END;
  /
  ```
* **Expected Output**:
  ```text
  Employee: Nina Professor
  Job Title: Assistant Professor
  Rank Number: 3
  Rank Title: Junior Academic
  Salary: RWF 88,000.00
  Promotion Status: Not eligible for promotion yet
  ```

---

### SECTION E: Loops (Basic, WHILE, and FOR)

#### Task E1: Basic LOOP Tuition Fee Calculator
* **PL/SQL Block**:
  ```sql
  DECLARE
      CURSOR c_courses IS
          SELECT course_name, credits
          FROM courses
          WHERE course_id >= 101
          ORDER BY course_id;
      
      v_course_name   courses.course_name%TYPE;
      v_credits       courses.credits%TYPE;
      v_total_credits NUMBER := 0;
      v_total_tuition NUMBER := 0;
      c_cost_per_cred CONSTANT NUMBER := 150000;
  BEGIN
      OPEN c_courses;
      LOOP
          FETCH c_courses INTO v_course_name, v_credits;
          EXIT WHEN c_courses%NOTFOUND OR v_total_credits >= 15;
          
          v_total_credits := v_total_credits + v_credits;
          v_total_tuition := v_total_credits * c_cost_per_cred;
          
          DBMS_OUTPUT.PUT_LINE('Added: ' || v_course_name || ' (' || v_credits || ') | Total: ' || 
                               v_total_credits || ' credits | RWF ' || TO_CHAR(v_total_tuition, 'FM999,999,990'));
      END LOOP;
      CLOSE c_courses;
      
      DBMS_OUTPUT.PUT_LINE('--------------------------------------------------');
      DBMS_OUTPUT.PUT_LINE('Final Total Credits: ' || v_total_credits);
      DBMS_OUTPUT.PUT_LINE('Final Total Tuition: RWF ' || TO_CHAR(v_total_tuition, 'FM999,999,990'));
      IF v_total_credits > 0 THEN
          DBMS_OUTPUT.PUT_LINE('Average Cost Per Credit: RWF ' || TO_CHAR(v_total_tuition / v_total_credits, 'FM999,999,990.00'));
      END IF;
  END;
  /
  ```
* **Expected Output**:
  ```text
  Added: Introduction to Programming (3) | Total: 3 credits | RWF 450,000
  Added: Database Management Systems (4) | Total: 7 credits | RWF 1,050,000
  Added: PL/SQL Programming (3) | Total: 10 credits | RWF 1,500,000
  Added: Data Structures (4) | Total: 14 credits | RWF 2,100,000
  Added: Web Development (3) | Total: 17 credits | RWF 2,550,000
  --------------------------------------------------
  Final Total Credits: 17
  Final Total Tuition: RWF 2,550,000
  Average Cost Per Credit: RWF 150,000.00
  ```

---

#### Task E2: WHILE Loop Department Salary Report
* **PL/SQL Block**:
  ```sql
  DECLARE
      CURSOR c_emp IS
          SELECT first_name, last_name, salary
          FROM employees
          WHERE department = 'Computer Science'
          ORDER BY salary DESC;
      
      v_first_name   employees.first_name%TYPE;
      v_last_name    employees.last_name%TYPE;
      v_salary       employees.salary%TYPE;
      
      v_count        NUMBER := 0;
      v_total_salary NUMBER := 0;
      v_high_earners NUMBER := 0;
      v_low_earners  NUMBER := 0;
      v_max_salary   NUMBER := 0;
      v_max_emp_name VARCHAR2(100) := '';
  BEGIN
      OPEN c_emp;
      FETCH c_emp INTO v_first_name, v_last_name, v_salary;
      
      WHILE c_emp%FOUND LOOP
          v_count := v_count + 1;
          v_total_salary := v_total_salary + v_salary;
          
          IF v_salary > 75000 THEN
              v_high_earners := v_high_earners + 1;
          END IF;
          
          IF v_salary < 65000 THEN
              v_low_earners := v_low_earners + 1;
          END IF;
          
          IF v_salary > v_max_salary THEN
              v_max_salary := v_salary;
              v_max_emp_name := v_first_name || ' ' || v_last_name;
          END IF;
          
          FETCH c_emp INTO v_first_name, v_last_name, v_salary;
      END LOOP;
      CLOSE c_emp;
      
      DBMS_OUTPUT.PUT_LINE('===== Computer Science Salary Report =====');
      DBMS_OUTPUT.PUT_LINE('Total Employees: ' || v_count);
      DBMS_OUTPUT.PUT_LINE('Total Salary Bill: RWF ' || TO_CHAR(v_total_salary, 'FM999,999,990'));
      IF v_count > 0 THEN
          DBMS_OUTPUT.PUT_LINE('Average Salary: RWF ' || TO_CHAR(ROUND(v_total_salary / v_count, 2), 'FM999,999,990.00'));
      END IF;
      DBMS_OUTPUT.PUT_LINE('High Earners (>75k): ' || v_high_earners);
      DBMS_OUTPUT.PUT_LINE('Low Earners (<65k): ' || v_low_earners);
      DBMS_OUTPUT.PUT_LINE('Highest Paid: ' || v_max_emp_name || ' - RWF ' || TO_CHAR(v_max_salary, 'FM999,999,990'));
      DBMS_OUTPUT.PUT_LINE('==========================================');
  END;
  /
  ```
* **Expected Output**:
  ```text
  ===== Computer Science Salary Report =====
  Total Employees: 15
  Total Salary Bill: RWF 1,082,000
  Average Salary: RWF 72,133.33
  High Earners (>75k): 5
  Low Earners (<65k): 4
  Highest Paid: Amy Professor - RWF 102,000
  ==========================================
  ```

---

#### Task E3: FOR Loop Academic Performance Table
* **PL/SQL Block**:
  ```sql
  DECLARE
      v_first_name      students.first_name%TYPE;
      v_last_name       students.last_name%TYPE;
      v_gpa             students.gpa%TYPE;
      v_enroll_count    NUMBER;
      v_honors          VARCHAR2(30);
      v_load            VARCHAR2(20);
      
      v_total_students  NUMBER := 0;
      v_summa_count     NUMBER := 0;
      v_magna_count     NUMBER := 0;
      v_cum_count       NUMBER := 0;
      v_sat_count       NUMBER := 0;
      v_prob_count      NUMBER := 0;
  BEGIN
      FOR v_id IN 1001..1010 LOOP
          SELECT first_name, last_name, gpa
          INTO v_first_name, v_last_name, v_gpa
          FROM students
          WHERE student_id = v_id;
          
          SELECT COUNT(*)
          INTO v_enroll_count
          FROM enrollments
          WHERE student_id = v_id;
          
          v_total_students := v_total_students + 1;
          
          v_honors := CASE
              WHEN v_gpa >= 3.9 THEN 'Summa Cum Laude'
              WHEN v_gpa >= 3.7 THEN 'Magna Cum Laude'
              WHEN v_gpa >= 3.5 THEN 'Cum Laude'
              WHEN v_gpa >= 3.0 THEN 'Satisfactory'
              ELSE 'Probation'
          END;
          
          CASE v_honors
              WHEN 'Summa Cum Laude' THEN v_summa_count := v_summa_count + 1;
              WHEN 'Magna Cum Laude' THEN v_magna_count := v_magna_count + 1;
              WHEN 'Cum Laude'       THEN v_cum_count   := v_cum_count   + 1;
              WHEN 'Satisfactory'    THEN v_sat_count   := v_sat_count   + 1;
              WHEN 'Probation'       THEN v_prob_count  := v_prob_count  + 1;
          END CASE;
          
          v_load := CASE
              WHEN v_enroll_count <= 1 THEN 'Under-enrolled'
              WHEN v_enroll_count <= 3 THEN 'Normal Load'
              ELSE 'Full Load'
          END;
          
          DBMS_OUTPUT.PUT_LINE('ID:' || v_id || ' | ' ||
                               RPAD(v_first_name || ' ' || v_last_name, 16) || ' | GPA:' ||
                               TO_CHAR(v_gpa, '0.0') || ' | ' ||
                               RPAD(v_honors, 18) || ' | ' || v_load);
      END LOOP;
      
      DBMS_OUTPUT.PUT_LINE('--------------------------------------------------');
      DBMS_OUTPUT.PUT_LINE('Total Students Processed: ' || v_total_students);
      DBMS_OUTPUT.PUT_LINE('Summa Cum Laude: ' || v_summa_count);
      DBMS_OUTPUT.PUT_LINE('Magna Cum Laude: ' || v_magna_count);
      DBMS_OUTPUT.PUT_LINE('Cum Laude: ' || v_cum_count);
      DBMS_OUTPUT.PUT_LINE('Satisfactory: ' || v_sat_count);
      DBMS_OUTPUT.PUT_LINE('Probation: ' || v_prob_count);
  END;
  /
  ```
* **Expected Output**:
  ```text
  ID:1001 | Alice Johnson    | GPA: 3.8 | Magna Cum Laude    | Full Load
  ID:1002 | Bob Smith        | GPA: 3.2 | Satisfactory       | Normal Load
  ID:1003 | Carol White      | GPA: 3.5 | Cum Laude          | Normal Load
  ID:1004 | David Green      | GPA: 2.9 | Probation          | Normal Load
  ID:1005 | Emma Davis       | GPA: 3.9 | Summa Cum Laude    | Normal Load
  ID:1006 | Frank Miller     | GPA: 3.4 | Satisfactory       | Normal Load
  ID:1007 | Grace Wilson     | GPA: 3.7 | Magna Cum Laude    | Normal Load
  ID:1008 | Henry Moore      | GPA: 3.1 | Satisfactory       | Normal Load
  ID:1009 | Ivy Taylor       | GPA: 3.6 | Cum Laude          | Normal Load
  ID:1010 | Jack Anderson    | GPA: 2.8 | Probation          | Normal Load
  --------------------------------------------------
  Total Students Processed: 10
  Summa Cum Laude: 1
  Magna Cum Laude: 2
  Cum Laude: 2
  Satisfactory: 3
  Probation: 2
  ```

---

### SECTION F: Capstone Integration

#### Task F1: Comprehensive Employee Profile Report
* **PL/SQL Block**:
  ```sql
  DECLARE
      v_emp              employees%ROWTYPE;
      v_years_service    NUMBER;
      v_service_status   VARCHAR2(30);
      v_pay_grade        NUMBER;
      v_raise_status     VARCHAR2(40);
      v_proposed_sal     NUMBER;
      
      v_colleagues_count NUMBER := 0;
      v_dept_max_sal     NUMBER := 0;
      v_earning_more     NUMBER := 0;
  BEGIN
      -- Step 1: Profile
      SELECT *
      INTO v_emp
      FROM employees
      WHERE employee_id = 5;
      
      v_years_service := ROUND(MONTHS_BETWEEN(SYSDATE, v_emp.hire_date) / 12, 1);
      
      IF v_years_service < 2 THEN
          v_service_status := 'Probationary';
      ELSIF v_years_service <= 5 THEN
          v_service_status := 'Confirmed';
      ELSE
          v_service_status := 'Senior Staff';
      END IF;
      
      -- Step 2: Salary Analysis
      v_pay_grade := CASE
          WHEN v_emp.salary >= 100000 THEN 5
          WHEN v_emp.salary >= 80000  THEN 4
          WHEN v_emp.salary >= 65000  THEN 3
          WHEN v_emp.salary >= 50000  THEN 2
          ELSE 1
      END;
      
      IF v_years_service > 3 AND v_emp.salary < 85000 THEN
          v_raise_status := 'Raise recommended';
          v_proposed_sal := v_emp.salary * 1.10;
      ELSE
          v_raise_status := 'No raise due';
          v_proposed_sal := v_emp.salary;
      END IF;
      
      -- Step 3: Department Summary using FOR loop over colleagues
      FOR rec IN (
          SELECT employee_id, salary
          FROM employees
          WHERE department = v_emp.department
      ) LOOP
          IF rec.employee_id != v_emp.employee_id THEN
              v_colleagues_count := v_colleagues_count + 1;
              
              IF rec.salary > v_emp.salary THEN
                  v_earning_more := v_earning_more + 1;
              END IF;
          END IF;
          
          IF rec.salary > v_dept_max_sal THEN
              v_dept_max_sal := rec.salary;
          END IF;
      END LOOP;
      
      -- Step 4: Report
      DBMS_OUTPUT.PUT_LINE('========================================');
      DBMS_OUTPUT.PUT_LINE(' EMPLOYEE PROFILE REPORT');
      DBMS_OUTPUT.PUT_LINE(' AUCA Staff Records System');
      DBMS_OUTPUT.PUT_LINE('========================================');
      DBMS_OUTPUT.PUT_LINE('Employee: ' || v_emp.first_name || ' ' || v_emp.last_name || ' (ID: ' || v_emp.employee_id || ')');
      DBMS_OUTPUT.PUT_LINE('Department: ' || v_emp.department);
      DBMS_OUTPUT.PUT_LINE('Job Title: ' || v_emp.job_title);
      DBMS_OUTPUT.PUT_LINE('Hire Date: ' || TO_CHAR(v_emp.hire_date, 'DD-MON-YY') || ' | Years of Service: ' || TO_CHAR(v_years_service, 'FM990.0'));
      DBMS_OUTPUT.PUT_LINE('Service Status: ' || v_service_status);
      DBMS_OUTPUT.PUT_LINE('----------------------------------------');
      DBMS_OUTPUT.PUT_LINE('Salary: RWF ' || TO_CHAR(v_emp.salary, 'FM999,999,990') || ' | Pay Grade: ' || v_pay_grade);
      DBMS_OUTPUT.PUT_LINE('Raise Status: ' || v_raise_status);
      DBMS_OUTPUT.PUT_LINE('Proposed Salary: RWF ' || TO_CHAR(v_proposed_sal, 'FM999,999,990'));
      DBMS_OUTPUT.PUT_LINE('----------------------------------------');
      DBMS_OUTPUT.PUT_LINE('Dept. Colleagues: ' || v_colleagues_count);
      DBMS_OUTPUT.PUT_LINE('Dept. Highest Salary: RWF ' || TO_CHAR(v_dept_max_sal, 'FM999,999,990'));
      DBMS_OUTPUT.PUT_LINE('Colleagues Earning More: ' || v_earning_more);
      DBMS_OUTPUT.PUT_LINE('========================================');
  END;
  /
  ```
* **Expected Output**:
  ```text
  ========================================
   EMPLOYEE PROFILE REPORT
   AUCA Staff Records System
  ========================================
  Employee: Tom Engineer (ID: 5)
  Department: Computer Science
  Job Title: Software Engineer
  Hire Date: 15-SEP-19 | Years of Service: 7.1
  Service Status: Senior Staff
  ----------------------------------------
  Salary: RWF 80,000 | Pay Grade: 4
  Raise Status: Raise recommended
  Proposed Salary: RWF 88,000
  ----------------------------------------
  Dept. Colleagues: 14
  Dept. Highest Salary: RWF 102,000
  Colleagues Earning More: 2
  ========================================
  ```

---

### SECTION G: Pure SQL vs PL/SQL Benchmark

#### Task G1: Pure SQL Benchmark
* **SQL Query**:
  ```sql
  SELECT 
      COUNT(*) AS total_employees,
      SUM(salary) AS total_salary_bill,
      ROUND(AVG(salary), 2) AS average_salary,
      COUNT(CASE WHEN salary > 75000 THEN 1 END) AS high_earners,
      COUNT(CASE WHEN salary < 65000 THEN 1 END) AS low_earners,
      MAX(first_name || ' ' || last_name) KEEP (DENSE_RANK LAST ORDER BY salary) AS highest_paid_name,
      MAX(salary) AS highest_paid_salary
  FROM employees
  WHERE department = 'Computer Science';
  ```
* **Side-by-Side Comparison (Task E2 vs Task G1)**:

| Metric | Task E2 (PL/SQL WHILE Loop) | Task G1 (Pure SQL Single Query) | Match Status |
| :--- | :--- | :--- | :---: |
| **Total Employees** | `15` | `15` | **YES** |
| **Total Salary Bill** | `RWF 1,082,000` | `1082000` | **YES** |
| **Average Salary** | `RWF 72,133.33` | `72133.33` | **YES** |
| **High Earners (>75k)**| `5` | `5` | **YES** |
| **Low Earners (<65k)** | `4` | `4` | **YES** |
| **Highest Paid Name** | `Amy Professor` | `Amy Professor` | **YES** |
| **Highest Paid Salary**| `RWF 102,000` | `102000` | **YES** |

* **Which Approach to Use in Practice and Why**:
  * For pure analytical aggregation across table data, **Pure SQL (Task G1)** is the superior choice. Pure SQL executes directly within the database's optimized C-kernel engine, eliminates PL/SQL-to-SQL context switching, takes advantage of parallel execution, and allows the Cost-Based Optimizer (CBO) to choose the most efficient access path.
  * **PL/SQL (Task E2 / F1)** is preferred when complex procedural branching, row-by-row transactional side-effects, multi-system validations, or custom business logging are required.

---

## 3. Lessons Learned & Practical Takeaways

1. **Schema Anchoring (`%TYPE` and `%ROWTYPE`)**:
   Anchoring variable types to schema definitions guarantees compile-time synchronization with the database dictionary and prevents type mismatch errors if column widths change.

2. **Avoiding Unintended Cartesian Products**:
   Joining multiple independent child tables directly to a parent table multiplies rows. Using correlated subqueries or separating queries maintains true aggregate counts.

3. **Control Flow Discipline**:
   Using Searched CASE expressions offers clear, readable condition evaluation compared to deeply nested IF/ELSE ladders.

4. **Performance Awareness**:
   Set-based SQL is always faster for data aggregation, while PL/SQL provides procedural power when business logic dictates complex sequential workflows.
