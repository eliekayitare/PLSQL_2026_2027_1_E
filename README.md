# AUCA - INSY 8311: Database Development with PL/SQL
## Assignment 3: Cursors and Advanced Data Processing (Group Assignment)

---

### Student Information
* **Student 1 Name**: Dufitimana Arsene Johnkelly
* **Student 1 ID**: `20251SEN009`
* **Student 2 Name**: Alexis MUGABE
* **Student 2 ID**: `20251SEN154`
* **Department**: Information Technology, Faculty of Science and Technology
* **Institution**: Adventist University of Central Africa (AUCA), Kigali, Rwanda
* **Dedicated Git Branch**: `20251SEN009_20251SEN154_Assignment3`

---

## Table of Contents
1. [Overview & Purpose](#1-overview--purpose)
2. [Database Environment & Verification](#2-database-environment--verification)
3. [How to Run the Solution Script](#3-how-to-run-the-solution-script)
4. [Section A: Recap of Previous Chapters](#4-section-a-recap-of-previous-chapters)
   - [Task A1: Top Academic Performers (SQL Query)](#task-a1-top-academic-performers-sql-query)
   - [Task A2: PL/SQL Fundamentals (No Cursors)](#task-a2-plsql-fundamentals-no-cursors)
5. [Section B: Implicit Cursors](#5-section-b-implicit-cursors)
   - [Task B1: SQL%ROWCOUNT and SQL%FOUND](#task-b1-sqlrowcount-and-sqlfound)
   - [Task B2: SQL%NOTFOUND & Lifecycle of Implicit Cursors](#task-b2-sqlnotfound--lifecycle-of-implicit-cursors)
6. [Section C: Explicit Cursors and Cursor Attributes](#6-section-c-explicit-cursors-and-cursor-attributes)
   - [Task C1: OPEN, FETCH, CLOSE with %ROWTYPE](#task-c1-open-fetch-close-with-rowtype)
   - [Task C2: Cursor Attributes (%ISOPEN, %ROWCOUNT)](#task-c2-cursor-attributes-isopen-rowcount)
7. [Section D: Cursor FOR Loops and Cursors with Parameters](#7-section-d-cursor-for-loops-and-cursors-with-parameters)
   - [Task D1: Course Roster with Parameterized Cursor](#task-d1-course-roster-with-parameterized-cursor)
   - [Task D2: Staff Above Their Department Average](#task-d2-staff-above-their-department-average)
8. [Section E: Cursor Variables](#8-section-e-cursor-variables)
   - [Task E1: One Cursor, Three Reports (SYS_REFCURSOR)](#task-e1-one-cursor-three-reports-sys_refcursor)
9. [Section F: FOR UPDATE and WHERE CURRENT OF](#9-section-f-for-update-and-where-current-of)
   - [Task F1: Score Curve for Introduction to Programming](#task-f1-score-curve-for-introduction-to-programming)
10. [Section G: Combined Challenge](#10-section-g-combined-challenge)
    - [Task G1: Computer Science Course Performance Report](#task-g1-computer-science-course-performance-report)
---

## 1. Overview & Purpose
In Assignment 2, procedural PL/SQL code was restricted to retrieving single records at a time using `SELECT INTO`. Real-world enterprise database applications, however, frequently require multi-row processing. 

This assignment focuses on cursor architectures and advanced row-by-row data processing in Oracle PL/SQL, including:
- **Implicit Cursors & Attributes**: `SQL%FOUND`, `SQL%NOTFOUND`, `SQL%ROWCOUNT`, and understanding why `SQL%ISOPEN` is always `FALSE`.
- **Explicit Cursors**: Full lifecycle management (`DECLARE`, `OPEN`, `FETCH`, `CLOSE`), record-based fetching (`%ROWTYPE`), and robust exception handling.
- **Cursor Attributes**: Monitoring cursor state via `%ISOPEN` and dynamic fetch counts via `%ROWCOUNT`.
- **Cursor FOR Loops & Parameterized Cursors**: Simplifying cursor lifecycles and passing dynamic runtime arguments.
- **Cursor Variables (`SYS_REFCURSOR`)**: Achieving runtime dynamic query binding and decoupling query declaration from row consumption.
- **Pessimistic Concurrency (`FOR UPDATE` & `WHERE CURRENT OF`)**: Ensuring ACID transaction safety, row locking, and localized in-place record updates.
- **End-to-End Enterprise Reporting**: Aggregating, categorizing, and summarizing complex multi-level relational datasets entirely inside PL/SQL loops.

---

## 2. Database Environment & Verification

### Connection Settings
* **DBMS**: Oracle Database 21c Express Edition (Release 21.0.0.0.0)
* **Pluggable Database (PDB)**: `XEPDB1`
* **Host / Port**: `localhost:1521`
* **User / Schema**: `lecturer`
* **Password**: `AUCA2025`


## 3. How to Run the Solution Script

### Method 1: Using Oracle SQL Developer
1. Launch **Oracle SQL Developer**.
2. Connect to the `lecturer` connection (`lecturer@localhost:1521/XEPDB1`).
3. Open the file `Assignment3/20251SEN009_20251SEN154_Assignment3.sql`.
4. Ensure DBMS Output is enabled by opening **View -> DBMS Output**, clicking the green **+** icon, and selecting the `lecturer` connection.
5. Click the **Run Script (F5)** button (or press `F5`) to execute the entire script from start to finish.
6. Observe the formatted output in the **Script Output** and **DBMS Output** tabs.

### Method 2: Using SQL*Plus (Command Line)
1. Open PowerShell or Command Prompt.
2. Navigate to your repository workspace:
   ```powershell
   cd d:\Development\Learning\PL_SQL_Assignment3\PLSQL_2026_2027_1_E
   ```
3. Run the following command to execute the script in SQL*Plus:
   ```powershell
   sqlplus lecturer/AUCA2025@localhost:1521/XEPDB1 @Assignment3/20251SEN009_20251SEN154_Assignment3.sql
   ```

---

## 4. Section A: Recap of Previous Chapters

### Task A1: Top Academic Performers (SQL Query)

#### Requirement
Write one plain SQL query (no PL/SQL) that lists every student who has at least one graded enrollment (`score IS NOT NULL`), showing full name, number of graded courses, average score (rounded to 1 decimal place) and highest score. Keep only students whose average score is 85 or above, add a column that ranks them by average score using `RANK()`, and order the result by that rank. In your README, state how many students your query returned.

#### Solution Query
```sql
SELECT 
    s.first_name || ' ' || s.last_name AS full_name,
    COUNT(e.score) AS graded_courses,
    ROUND(AVG(e.score), 1) AS average_score,
    MAX(e.score) AS highest_score,
    RANK() OVER (ORDER BY AVG(e.score) DESC) AS rank
FROM students s
JOIN enrollments e ON s.student_id = e.student_id
WHERE e.score IS NOT NULL
GROUP BY s.student_id, s.first_name, s.last_name
HAVING AVG(e.score) >= 85
ORDER BY rank, full_name;
```

#### Approach & Implementation Details
- **Join & Filter**: An inner join connects `STUDENTS` to `ENROLLMENTS`, filtered by `WHERE e.score IS NOT NULL` to exclude ungraded enrollments before grouping.
- **Aggregation**: Grouping is performed by `s.student_id, s.first_name, s.last_name` to prevent collisions between students sharing identical names.
- **HAVING Clause**: Filters the aggregated groups to retain only students with an average score of $\ge 85$.
- **Analytic Function**: `RANK() OVER (ORDER BY AVG(e.score) DESC)` assigns dense competitive rankings based on the calculated average score.

#### Verification & Output
* **Number of Students Returned**: **28 students**
* Top student: **Opal Turner** (1 graded course, Average: 95.0, Highest: 95.0, Rank: 1)
* Second student: **Chloe Lopez** (1 graded course, Average: 94.5, Highest: 94.5, Rank: 2)
* Third student: **Emma Davis** (3 graded courses, Average: 94.2, Highest: 95.0, Rank: 3)
* Cutoff rank: **Leo Jackson** and **Amy King** (Rank: 27, Average: 85.0).

---

### Task A2: PL/SQL Fundamentals (No Cursors)

#### Requirement
Using a numeric `FOR` loop over `course_id` 101 to 115, `SELECT INTO` and variables declared with `%TYPE`, print one line per course showing the course code, credits, number of enrolled students and a fill rate (`enrolled / max_students * 100`, rounded to 1 decimal place). Use a `CASE` to label each course by fill rate:
- below 20%: 'Low Demand'
- 20% to below 50%: 'Moderate Demand'
- 50% or more: 'High Demand'

Use `IF` statements to keep a count for each label and print the three counts after the loop. In your README, explain in two or three sentences why this approach runs one query per course, and which cursor from this assignment would do the same work more efficiently.

#### Solution Code
```sql
DECLARE
    v_course_code   courses.course_code%TYPE;
    v_credits       courses.credits%TYPE;
    v_max_students  courses.max_students%TYPE;
    v_enrolled      courses.max_students%TYPE;
    v_fill_rate     NUMBER(5,1);
    v_label         VARCHAR2(20);
    v_low_count     NUMBER := 0;
    v_mod_count     NUMBER := 0;
    v_high_count    NUMBER := 0;
BEGIN
    FOR v_course_id IN 101..115 LOOP
        SELECT c.course_code, 
               c.credits, 
               c.max_students, 
               COUNT(e.enrollment_id)
        INTO v_course_code, 
             v_credits, 
             v_max_students, 
             v_enrolled
        FROM courses c
        LEFT JOIN enrollments e ON c.course_id = e.course_id
        WHERE c.course_id = v_course_id
        GROUP BY c.course_code, c.credits, c.max_students;
        
        v_fill_rate := ROUND((v_enrolled / v_max_students) * 100, 1);
        
        v_label := CASE 
            WHEN v_fill_rate < 20 THEN 'Low Demand'
            WHEN v_fill_rate < 50 THEN 'Moderate Demand'
            ELSE 'High Demand'
        END;
        
        IF v_label = 'Low Demand' THEN
            v_low_count := v_low_count + 1;
        ELSIF v_label = 'Moderate Demand' THEN
            v_mod_count := v_mod_count + 1;
        ELSE
            v_high_count := v_high_count + 1;
        END IF;
        
        DBMS_OUTPUT.PUT_LINE('Course: ' || RPAD(v_course_code, 8) || 
                             ' | Credits: ' || v_credits || 
                             ' | Enrolled: ' || LPAD(v_enrolled, 2) || '/' || LPAD(v_max_students, 2) || 
                             ' | Fill Rate: ' || LPAD(TO_CHAR(v_fill_rate, 'FM990.0'), 5) || '%' || 
                             ' | Status: ' || v_label);
    END LOOP;
    
    DBMS_OUTPUT.PUT_LINE('------------------------------------------------------------');
    DBMS_OUTPUT.PUT_LINE('SUMMARY COUNTS:');
    DBMS_OUTPUT.PUT_LINE('  Low Demand Courses     : ' || v_low_count);
    DBMS_OUTPUT.PUT_LINE('  Moderate Demand Courses: ' || v_mod_count);
    DBMS_OUTPUT.PUT_LINE('  High Demand Courses    : ' || v_high_count);
END;
/
```

#### Explanation Required by Prompt
> **Why this approach runs one query per course:**
> Because the `SELECT INTO` statement resides within the body of the numeric `FOR` loop, the PL/SQL runtime engine must switch context to the Oracle SQL engine on each iteration to parse and execute a separate database query for every individual `course_id` (15 total context switches).
>
> **Which cursor would do the same work more efficiently:**
> An **explicit cursor** or **cursor FOR loop** joining `courses` and `enrollments` in a single query across all 15 courses would perform the work far more efficiently. The SQL engine executes once, and PL/SQL retrieves all 15 rows with minimal context switching and zero redundant query parsing overhead.

#### Verification & Output
```text
Course: CS101    | Credits: 3 | Enrolled: 10/35 | Fill Rate:  28.6% | Status: Moderate Demand
Course: CS201    | Credits: 4 | Enrolled:  9/30 | Fill Rate:  30.0% | Status: Moderate Demand
Course: CS202    | Credits: 3 | Enrolled: 10/25 | Fill Rate:  40.0% | Status: Moderate Demand
Course: CS301    | Credits: 4 | Enrolled:  6/30 | Fill Rate:  20.0% | Status: Moderate Demand
Course: CS302    | Credits: 3 | Enrolled:  6/35 | Fill Rate:  17.1% | Status: Low Demand
Course: CS401    | Credits: 4 | Enrolled:  4/25 | Fill Rate:  16.0% | Status: Low Demand
Course: CS402    | Credits: 3 | Enrolled:  4/30 | Fill Rate:  13.3% | Status: Low Demand
Course: CS403    | Credits: 3 | Enrolled:  4/28 | Fill Rate:  14.3% | Status: Low Demand
Course: CS404    | Credits: 4 | Enrolled:  3/30 | Fill Rate:  10.0% | Status: Low Demand
Course: CS501    | Credits: 4 | Enrolled:  2/20 | Fill Rate:  10.0% | Status: Low Demand
Course: MATH101  | Credits: 4 | Enrolled:  4/40 | Fill Rate:  10.0% | Status: Low Demand
Course: MATH201  | Credits: 3 | Enrolled:  4/35 | Fill Rate:  11.4% | Status: Low Demand
Course: BUS101   | Credits: 3 | Enrolled:  3/40 | Fill Rate:   7.5% | Status: Low Demand
Course: PSY101   | Credits: 3 | Enrolled:  3/45 | Fill Rate:   6.7% | Status: Low Demand
Course: ENG101   | Credits: 3 | Enrolled:  3/35 | Fill Rate:   8.6% | Status: Low Demand
------------------------------------------------------------
SUMMARY COUNTS:
  Low Demand Courses     : 11
  Moderate Demand Courses: 4
  High Demand Courses    : 0
```

---

## 5. Section B: Implicit Cursors

### Task B1: SQL%ROWCOUNT and SQL%FOUND

#### Requirement
Write a block that sets the status of every graded enrollment in the Mathematics department's courses to 'Completed' with a single UPDATE (find the courses with a subquery on `COURSES.department`; do not type the course IDs). Immediately after the UPDATE, use `SQL%FOUND` and `SQL%ROWCOUNT` to print either `'X enrollment(s) marked as Completed'` or `'No enrollments updated'`. End with `ROLLBACK` and print `'Changes rolled back'`. Explain in a comment what `COMMIT` would have done instead.

#### Solution Code
```sql
BEGIN
    UPDATE enrollments
    SET status = 'Completed'
    WHERE score IS NOT NULL
      AND course_id IN (
          SELECT course_id 
          FROM courses 
          WHERE department = 'Mathematics'
      );
      
    IF SQL%FOUND THEN
        DBMS_OUTPUT.PUT_LINE(SQL%ROWCOUNT || ' enrollment(s) marked as Completed');
    ELSE
        DBMS_OUTPUT.PUT_LINE('No enrollments updated');
    END IF;
    
    ROLLBACK;
    DBMS_OUTPUT.PUT_LINE('Changes rolled back');
END;
/
```

#### Conceptual Explanation: COMMIT vs. ROLLBACK
> **What COMMIT would have done instead:**
> If `COMMIT` were executed in place of `ROLLBACK`, the status of all 8 matching enrollments would have been permanently updated from `'Active'` to `'Completed'` in the datafiles on disk. Because the lab schema is a shared reference environment for subsequent tasks and grading, committing changes would corrupt the baseline state and invalidate dependent queries. `ROLLBACK` undoes all DML modifications made during the transaction.

#### Verification & Output
```text
8 enrollment(s) marked as Completed
Changes rolled back
```

---

### Task B2: SQL%NOTFOUND & Lifecycle of Implicit Cursors

#### Requirement
Declare two variables, `v_student_id` and `v_course_id`, and write a DELETE that removes the enrollment matching both. Use `SQL%NOTFOUND` to print `'No enrollment found for student X in course Y'` when nothing was deleted, and `'Enrollment removed'` otherwise. Run the block twice: once with student 1050 and course 999, and once with student 1050 and course 105. End each run with `ROLLBACK`. In a comment, explain why `SQL%ISOPEN` always returns `FALSE`.

#### Solution Code
```sql
-- Run 1: Student 1050 and Course 999 (Non-existent course)
DECLARE
    v_student_id enrollments.student_id%TYPE := 1050;
    v_course_id  enrollments.course_id%TYPE  := 999;
BEGIN
    DELETE FROM enrollments
    WHERE student_id = v_student_id
      AND course_id  = v_course_id;
      
    IF SQL%NOTFOUND THEN
        DBMS_OUTPUT.PUT_LINE('No enrollment found for student ' || v_student_id || ' in course ' || v_course_id);
    ELSE
        DBMS_OUTPUT.PUT_LINE('Enrollment removed');
    END IF;
    
    ROLLBACK;
END;
/

-- Run 2: Student 1050 and Course 105 (Existing enrollment)
DECLARE
    v_student_id enrollments.student_id%TYPE := 1050;
    v_course_id  enrollments.course_id%TYPE  := 105;
BEGIN
    DELETE FROM enrollments
    WHERE student_id = v_student_id
      AND course_id  = v_course_id;
      
    IF SQL%NOTFOUND THEN
        DBMS_OUTPUT.PUT_LINE('No enrollment found for student ' || v_student_id || ' in course ' || v_course_id);
    ELSE
        DBMS_OUTPUT.PUT_LINE('Enrollment removed');
    END IF;
    
    ROLLBACK;
END;
/
```

#### Conceptual Explanation: Why SQL%ISOPEN Always Returns FALSE
> **Why SQL%ISOPEN always returns FALSE:**
> Oracle completely manages the lifecycle of implicit cursors automatically. When a DML statement (such as `DELETE`, `UPDATE`, `INSERT`) or a `SELECT INTO` executes, Oracle opens an internal cursor work area, parses the statement, performs the data manipulation, and immediately closes the cursor as soon as execution completes. By the time control passes to the following line of PL/SQL where `SQL%ISOPEN` is inspected, the cursor is already closed. Therefore, `SQL%ISOPEN` always evaluates to `FALSE`.

#### Verification & Output
* **Run 1 Output**:
  ```text
  No enrollment found for student 1050 in course 999
  ```
* **Run 2 Output**:
  ```text
  Enrollment removed
  ```

---

## 6. Section C: Explicit Cursors and Cursor Attributes

### Task C1: OPEN, FETCH, CLOSE with %ROWTYPE

#### Requirement
Declare an explicit cursor that returns the `student_id`, full name, email and GPA of every student in the 2024-09-01 cohort (`STUDENTS.enrollment_date = DATE '2024-09-01'`), ordered by GPA from highest to lowest. Declare one record variable with `cursor_name%ROWTYPE`. Using `OPEN`, a basic `LOOP` with `FETCH` and `EXIT WHEN %NOTFOUND`, and `CLOSE`, print a numbered list, then the total number of students and the cohort's average GPA (calculated inside the loop, not with `AVG`). Ensure cursors are closed in the `EXCEPTION` section if an error occurs.

#### Solution Code
```sql
DECLARE
    CURSOR cur_cohort IS
        SELECT student_id,
               first_name || ' ' || last_name AS full_name,
               email,
               gpa
        FROM students
        WHERE enrollment_date = DATE '2024-09-01'
        ORDER BY gpa DESC;
        
    v_student_rec cur_cohort%ROWTYPE;
    v_total_count NUMBER := 0;
    v_sum_gpa     NUMBER := 0;
    v_avg_gpa     NUMBER := 0;
BEGIN
    OPEN cur_cohort;
    LOOP
        FETCH cur_cohort INTO v_student_rec;
        EXIT WHEN cur_cohort%NOTFOUND;
        
        v_total_count := v_total_count + 1;
        v_sum_gpa     := v_sum_gpa + v_student_rec.gpa;
        
        DBMS_OUTPUT.PUT_LINE(v_total_count || '. ' || 
                             v_student_rec.full_name || ' (' || 
                             v_student_rec.student_id || ') | ' || 
                             v_student_rec.email || ' | GPA ' || 
                             TO_CHAR(v_student_rec.gpa, 'FM990.00'));
    END LOOP;
    CLOSE cur_cohort;
    
    IF v_total_count > 0 THEN
        v_avg_gpa := ROUND(v_sum_gpa / v_total_count, 2);
    END IF;
    
    DBMS_OUTPUT.PUT_LINE('------------------------------------------------------------');
    DBMS_OUTPUT.PUT_LINE('Total Students: ' || v_total_count);
    DBMS_OUTPUT.PUT_LINE('Cohort Average GPA: ' || TO_CHAR(v_avg_gpa, 'FM990.00'));
EXCEPTION
    WHEN OTHERS THEN
        IF cur_cohort%ISOPEN THEN
            CLOSE cur_cohort;
        END IF;
        RAISE;
END;
/
```

#### Verification & Output
```text
1. Emma Davis (1005) | emma.d@email.com | GPA 3.90
2. Opal Turner (1041) | opal.t@email.com | GPA 3.90
3. Chloe Lopez (1029) | chloe.l@email.com | GPA 3.90
4. Mia Martin (1013) | mia.m@email.com | GPA 3.80
5. Yara Allen (1025) | yara.a@email.com | GPA 3.70
6. Kara Carter (1037) | kara.c@email.com | GPA 3.70
7. Willow Sanchez (1049) | willow.s@email.com | GPA 3.70
8. Gina Adams (1033) | gina.a@email.com | GPA 3.60
9. Sophia Evans (1045) | sophia.e@email.com | GPA 3.60
10. Ivy Taylor (1009) | ivy.t@email.com | GPA 3.60
11. Uma Rodriguez (1021) | uma.r@email.com | GPA 3.60
12. Quinn Garcia (1017) | quinn.g@email.com | GPA 3.50
------------------------------------------------------------
Total Students: 12
Cohort Average GPA: 3.71
```

---

### Task C2: Cursor Attributes (%ISOPEN, %ROWCOUNT)

#### Requirement
Declare an explicit cursor over `EMPLOYEES` ordered by salary, highest first. Before opening it, use `%ISOPEN` to print the cursor state, then open it and print the state again. Fetch rows until you have printed the top 5 earners, using `%ROWCOUNT` (not a separate counter variable) both to number each line and to stop the loop. After the loop, print the value of `%ROWCOUNT`, close the cursor and print the state a third time. In a comment, explain why `%ROWCOUNT` after the loop is not the number of employees in the table.

#### Solution Code
```sql
DECLARE
    CURSOR cur_emp IS
        SELECT employee_id,
               first_name || ' ' || last_name AS full_name,
               job_title,
               salary
        FROM employees
        ORDER BY salary DESC;
        
    v_emp_rec cur_emp%ROWTYPE;
BEGIN
    -- Check 1: Before OPEN
    DBMS_OUTPUT.PUT_LINE('Cursor state before OPEN: %ISOPEN = ' || 
                         CASE WHEN cur_emp%ISOPEN THEN 'TRUE' ELSE 'FALSE' END);
                         
    OPEN cur_emp;
    
    -- Check 2: After OPEN
    DBMS_OUTPUT.PUT_LINE('Cursor state after OPEN : %ISOPEN = ' || 
                         CASE WHEN cur_emp%ISOPEN THEN 'TRUE' ELSE 'FALSE' END);
    DBMS_OUTPUT.PUT_LINE('------------------------------------------------------------');
    
    LOOP
        FETCH cur_emp INTO v_emp_rec;
        EXIT WHEN cur_emp%NOTFOUND;
        
        DBMS_OUTPUT.PUT_LINE(cur_emp%ROWCOUNT || '. ' || 
                             RPAD(v_emp_rec.full_name, 18) || ' | ' || 
                             RPAD(v_emp_rec.job_title, 24) || ' | Salary: $' || 
                             TO_CHAR(v_emp_rec.salary, 'FM999,990.00'));
                             
        EXIT WHEN cur_emp%ROWCOUNT = 5;
    END LOOP;
    
    DBMS_OUTPUT.PUT_LINE('------------------------------------------------------------');
    -- %ROWCOUNT evaluated while cursor remains open
    DBMS_OUTPUT.PUT_LINE('Value of %ROWCOUNT after loop: ' || cur_emp%ROWCOUNT);
    
    CLOSE cur_emp;
    
    -- Check 3: After CLOSE
    DBMS_OUTPUT.PUT_LINE('Cursor state after CLOSE: %ISOPEN = ' || 
                         CASE WHEN cur_emp%ISOPEN THEN 'TRUE' ELSE 'FALSE' END);
EXCEPTION
    WHEN OTHERS THEN
        IF cur_emp%ISOPEN THEN
            CLOSE cur_emp;
        END IF;
        RAISE;
END;
/
```

#### Conceptual Explanation: Why %ROWCOUNT is 5
> **Why %ROWCOUNT after the loop is not the total number of employees in the table:**
> The `%ROWCOUNT` cursor attribute records the cumulative number of rows fetched by `FETCH` statements against that specific active cursor work area up to that point in time. It does *not* query or know the total count of rows in the table. Because our loop was explicitly instructed to stop after fetching 5 rows (`EXIT WHEN cur_emp%ROWCOUNT = 5`), only 5 rows were brought into the cursor buffer, so `%ROWCOUNT` equals 5 even though `EMPLOYEES` contains 40 rows.

#### Verification & Output
```text
Cursor state before OPEN: %ISOPEN = FALSE
Cursor state after OPEN : %ISOPEN = TRUE
------------------------------------------------------------
1. Amy Professor      | Professor                | Salary: $102,000.00
2. Tina Professor     | Professor                | Salary: $98,000.00
3. David Professor    | Professor                | Salary: $95,000.00
4. Laura Professor    | Professor                | Salary: $91,000.00
5. Nina Professor     | Professor                | Salary: $88,000.00
------------------------------------------------------------
Value of %ROWCOUNT after loop: 5
Cursor state after CLOSE: %ISOPEN = FALSE
```

---

## 7. Section D: Cursor FOR Loops and Cursors with Parameters

### Task D1: Course Roster with Parameterized Cursor

#### Requirement
Declare a cursor with one parameter, `p_course_id`, that returns the full name, score and grade of every student enrolled in that course, ordered by score (highest first, ungraded last). Use a cursor `FOR` loop to print a roster for each of the courses 101, 103 and 110. For each course print a heading with the course name, one line per student (show `'Not graded'` for a `NULL` score), then the number of students, the number graded and the average of the graded scores. If a course has no students, print `'No students enrolled'`.

#### Solution Code
```sql
DECLARE
    CURSOR cur_roster (p_course_id courses.course_id%TYPE) IS
        SELECT s.first_name || ' ' || s.last_name AS full_name,
               e.score,
               e.grade
        FROM enrollments e
        JOIN students s ON e.student_id = s.student_id
        WHERE e.course_id = p_course_id
        ORDER BY e.score DESC NULLS LAST;
        
    CURSOR cur_courses IS
        SELECT course_id, course_name
        FROM courses
        WHERE course_id IN (101, 103, 110)
        ORDER BY CASE course_id 
                    WHEN 101 THEN 1 
                    WHEN 103 THEN 2 
                    WHEN 110 THEN 3 
                 END;

    v_total_students  NUMBER;
    v_graded_students NUMBER;
    v_sum_score       NUMBER;
    v_avg_score       NUMBER;
BEGIN
    FOR c_rec IN cur_courses LOOP
        DBMS_OUTPUT.PUT_LINE('============================================================');
        DBMS_OUTPUT.PUT_LINE('Course: ' || c_rec.course_name || ' (ID: ' || c_rec.course_id || ')');
        DBMS_OUTPUT.PUT_LINE('============================================================');
        
        v_total_students  := 0;
        v_graded_students := 0;
        v_sum_score       := 0;
        
        FOR r_rec IN cur_roster(c_rec.course_id) LOOP
            v_total_students := v_total_students + 1;
            
            IF r_rec.score IS NOT NULL THEN
                v_graded_students := v_graded_students + 1;
                v_sum_score       := v_sum_score + r_rec.score;
                DBMS_OUTPUT.PUT_LINE('  ' || LPAD(v_total_students, 2) || '. ' || 
                                     RPAD(r_rec.full_name, 18) || ' | Score: ' || 
                                     LPAD(TO_CHAR(r_rec.score, 'FM990.0'), 5) || 
                                     ' | Grade: ' || r_rec.grade);
            ELSE
                DBMS_OUTPUT.PUT_LINE('  ' || LPAD(v_total_students, 2) || '. ' || 
                                     RPAD(r_rec.full_name, 18) || ' | Score: Not graded | Grade: N/A');
            END IF;
        END LOOP;
        
        IF v_total_students = 0 THEN
            DBMS_OUTPUT.PUT_LINE('  No students enrolled');
        ELSE
            DBMS_OUTPUT.PUT_LINE('------------------------------------------------------------');
            DBMS_OUTPUT.PUT_LINE('  Total Students Enrolled : ' || v_total_students);
            DBMS_OUTPUT.PUT_LINE('  Total Graded Students   : ' || v_graded_students);
            IF v_graded_students > 0 THEN
                v_avg_score := ROUND(v_sum_score / v_graded_students, 1);
                DBMS_OUTPUT.PUT_LINE('  Average Graded Score    : ' || TO_CHAR(v_avg_score, 'FM990.0'));
            ELSE
                DBMS_OUTPUT.PUT_LINE('  Average Graded Score    : N/A (no graded students)');
            END IF;
        END IF;
        DBMS_OUTPUT.PUT_LINE(' ');
    END LOOP;
END;
/
```

#### Verification & Output
```text
============================================================
Course: Introduction to Programming (ID: 101)
============================================================
   1. Emma Davis         | Score:  95.0 | Grade: A
   2. Alice Johnson      | Score:  92.5 | Grade: A
   3. Leo Jackson        | Score:  83.5 | Grade: B
   4. Frank Miller       | Score:  83.0 | Grade: B
   5. Bob Smith          | Score:  82.5 | Grade: B
   6. Dan Hill           | Score:  82.0 | Grade: B
   7. Tom Clark          | Score:  80.5 | Grade: B
   8. Henry Moore        | Score:  78.5 | Grade: B
   9. Tyler Edwards      | Score:  75.0 | Grade: C
  10. Nick Roberts       | Score:  72.5 | Grade: C
------------------------------------------------------------
  Total Students Enrolled : 10
  Total Graded Students   : 10
  Average Graded Score    : 82.5
 
============================================================
Course: PL/SQL Programming (ID: 103)
============================================================
   1. Kate Thomas        | Score:  94.0 | Grade: A
   2. Vince Stewart      | Score:  92.5 | Grade: A
   3. Mia Martin         | Score:  89.5 | Grade: A
   4. Grace Wilson       | Score:  89.0 | Grade: A
   5. Quinn Garcia       | Score:  86.0 | Grade: B
   6. Finn Green         | Score:  84.5 | Grade: B
   7. Victor Lewis       | Score:  81.0 | Grade: B
   8. David Green        | Score:  72.0 | Grade: C
   9. Carol White        | Score: Not graded | Grade: N/A
  10. Alice Johnson      | Score: Not graded | Grade: N/A
------------------------------------------------------------
  Total Students Enrolled : 10
  Total Graded Students   : 8
  Average Graded Score    : 86.1
 
============================================================
Course: Machine Learning (ID: 110)
============================================================
   1. Chloe Lopez        | Score:  94.5 | Grade: A
   2. Maya Perez         | Score:  93.0 | Grade: A
------------------------------------------------------------
  Total Students Enrolled : 2
  Total Graded Students   : 2
  Average Graded Score    : 93.8
```

---

### Task D2: Staff Above Their Department Average

#### Requirement
Use an outer cursor `FOR` loop over `DEPARTMENTS`. For each department, calculate its average salary, then open a second cursor with two parameters, `p_department` and `p_min_salary`, that returns the employees of that department earning more than `p_min_salary`. Pass the department's average as `p_min_salary` and print those employees with their salary and how far above the average they are. Departments with no staff must print `'No staff in this department'`. At the end, print the total number of employees listed across all departments.

#### Solution Code
```sql
DECLARE
    CURSOR cur_dept IS
        SELECT department_name
        FROM departments
        ORDER BY department_id;
        
    CURSOR cur_staff_above (
        p_department employees.department%TYPE,
        p_min_salary employees.salary%TYPE
    ) IS
        SELECT first_name || ' ' || last_name AS full_name,
               salary
        FROM employees
        WHERE department = p_department
          AND salary > p_min_salary
        ORDER BY salary DESC;

    v_avg_salary        employees.salary%TYPE;
    v_dept_staff_count  NUMBER;
    v_above_count       NUMBER;
    v_total_listed      NUMBER := 0;
BEGIN
    FOR d_rec IN cur_dept LOOP
        DBMS_OUTPUT.PUT_LINE('============================================================');
        DBMS_OUTPUT.PUT_LINE('Department: ' || d_rec.department_name);
        
        SELECT COUNT(*), AVG(salary)
        INTO v_dept_staff_count, v_avg_salary
        FROM employees
        WHERE department = d_rec.department_name;
        
        IF v_dept_staff_count = 0 THEN
            DBMS_OUTPUT.PUT_LINE('  No staff in this department');
        ELSE
            DBMS_OUTPUT.PUT_LINE('  Department Staff Count: ' || v_dept_staff_count || 
                                 ' | Average Salary: $' || TO_CHAR(ROUND(v_avg_salary, 2), 'FM999,990.00'));
            DBMS_OUTPUT.PUT_LINE('  Staff earning above department average:');
            
            v_above_count := 0;
            FOR e_rec IN cur_staff_above(d_rec.department_name, v_avg_salary) LOOP
                v_above_count  := v_above_count + 1;
                v_total_listed := v_total_listed + 1;
                DBMS_OUTPUT.PUT_LINE('    * ' || RPAD(e_rec.full_name, 18) || 
                                     ' | Salary: $' || TO_CHAR(e_rec.salary, 'FM999,990.00') || 
                                     ' | Above Avg: +$' || TO_CHAR(ROUND(e_rec.salary - v_avg_salary, 2), 'FM999,990.00'));
            END LOOP;
            
            IF v_above_count = 0 THEN
                DBMS_OUTPUT.PUT_LINE('    (No staff members earn strictly above the department average)');
            END IF;
        END IF;
        DBMS_OUTPUT.PUT_LINE(' ');
    END LOOP;
    
    DBMS_OUTPUT.PUT_LINE('============================================================');
    DBMS_OUTPUT.PUT_LINE('Total employees listed across all departments: ' || v_total_listed);
    DBMS_OUTPUT.PUT_LINE('============================================================');
END;
/
```

#### Verification & Output
```text
============================================================
Department: Computer Science
  Department Staff Count: 16 | Average Salary: $71,687.50
  Staff earning above department average:
    * Amy Professor      | Salary: $102,000.00 | Above Avg: +$30,312.50
    * John Manager       | Salary: $85,000.00 | Above Avg: +$13,312.50
    * Tom Engineer       | Salary: $80,000.00 | Above Avg: +$8,312.50
    * Umar Developer     | Salary: $79,000.00 | Above Avg: +$7,312.50
    * Olivia Developer   | Salary: $78,000.00 | Above Avg: +$6,312.50
    * Sarah Developer    | Salary: $75,000.00 | Above Avg: +$3,312.50
    * Oscar Developer    | Salary: $74,000.00 | Above Avg: +$2,312.50
    * Ian Developer      | Salary: $73,000.00 | Above Avg: +$1,312.50
 
============================================================
Department: Mathematics
  Department Staff Count: 4 | Average Salary: $82,500.00
  Staff earning above department average:
    * Tina Professor     | Salary: $98,000.00 | Above Avg: +$15,500.00
    * David Professor    | Salary: $95,000.00 | Above Avg: +$12,500.00
    * Nina Professor     | Salary: $88,000.00 | Above Avg: +$5,500.00
 
============================================================
Department: Business
  Department Staff Count: 9 | Average Salary: $57,444.44
  Staff earning above department average:
    * Chris Analyst      | Salary: $68,000.00 | Above Avg: +$10,555.56
    * Jessica Analyst    | Salary: $67,000.00 | Above Avg: +$9,555.56
    * Emma Coordinator   | Salary: $60,000.00 | Above Avg: +$2,555.56
    * Helen Coordinator  | Salary: $59,000.00 | Above Avg: +$1,555.56
    * Maria Designer     | Salary: $58,000.00 | Above Avg: +$555.56
 
============================================================
Department: Engineering
  Department Staff Count: 6 | Average Salary: $69,666.67
  Staff earning above department average:
    * Kyle Researcher    | Salary: $85,000.00 | Above Avg: +$15,333.33
    * Patricia Engineer  | Salary: $77,000.00 | Above Avg: +$7,333.33
    * George Engineer    | Salary: $76,000.00 | Above Avg: +$6,333.33
    * Paul Engineer      | Salary: $72,000.00 | Above Avg: +$2,333.33
 
============================================================
Department: Psychology
  Department Staff Count: 5 | Average Salary: $67,000.00
  Staff earning above department average:
    * Laura Professor    | Salary: $91,000.00 | Above Avg: +$24,000.00
    * Brian Researcher   | Salary: $82,000.00 | Above Avg: +$15,000.00
 
============================================================
Department: English
  No staff in this department
 
============================================================
Total employees listed across all departments: 22
============================================================
```

---

## 8. Section E: Cursor Variables

### Task E1: One Cursor, Three Reports (SYS_REFCURSOR)

#### Requirement
Declare a variable of type `SYS_REFCURSOR` and a variable `v_report` that holds one of `'HONOURS'`, `'PROBATION'` or `'NEW_INTAKE'`. Use `IF/ELSIF` (or `CASE`) to `OPEN` the cursor variable `FOR` a different query in each case, each returning the same columns (`student_id`, full name, GPA, enrollment_date):
- `'HONOURS'`: students with a GPA of 3.7 or above, highest GPA first;
- `'PROBATION'`: students with a GPA below 3.0, lowest GPA first;
- `'NEW_INTAKE'`: students whose `enrollment_date` is on or after 1 September 2024, most recent first;
- any other value: print `'Unknown report type'` without opening the cursor.

Fetch and print the rows with one common loop, then print the row count using the cursor variable's `%ROWCOUNT` and close it. Run your block with each of the four cases and include all four outputs in your report.

#### Solution Code Template
```sql
DECLARE
    v_cursor        SYS_REFCURSOR;
    v_report        VARCHAR2(30) := 'HONOURS'; -- Tested with 'HONOURS', 'PROBATION', 'NEW_INTAKE', 'INVALID_TYPE'
    v_student_id    students.student_id%TYPE;
    v_full_name     VARCHAR2(100);
    v_gpa           students.gpa%TYPE;
    v_enroll_date   students.enrollment_date%TYPE;
BEGIN
    IF v_report = 'HONOURS' THEN
        OPEN v_cursor FOR
            SELECT student_id, first_name || ' ' || last_name, gpa, enrollment_date
            FROM students
            WHERE gpa >= 3.7
            ORDER BY gpa DESC, student_id ASC;
    ELSIF v_report = 'PROBATION' THEN
        OPEN v_cursor FOR
            SELECT student_id, first_name || ' ' || last_name, gpa, enrollment_date
            FROM students
            WHERE gpa < 3.0
            ORDER BY gpa ASC, student_id ASC;
    ELSIF v_report = 'NEW_INTAKE' THEN
        OPEN v_cursor FOR
            SELECT student_id, first_name || ' ' || last_name, gpa, enrollment_date
            FROM students
            WHERE enrollment_date >= DATE '2024-09-01'
            ORDER BY enrollment_date DESC, student_id ASC;
    ELSE
        DBMS_OUTPUT.PUT_LINE('Unknown report type: ' || v_report);
        RETURN;
    END IF;

    DBMS_OUTPUT.PUT_LINE('============================================================');
    DBMS_OUTPUT.PUT_LINE('REPORT: ' || v_report);
    DBMS_OUTPUT.PUT_LINE('============================================================');

    LOOP
        FETCH v_cursor INTO v_student_id, v_full_name, v_gpa, v_enroll_date;
        EXIT WHEN v_cursor%NOTFOUND;
        DBMS_OUTPUT.PUT_LINE(LPAD(v_cursor%ROWCOUNT, 2) || '. [' || v_student_id || '] ' || 
                             RPAD(v_full_name, 20) || ' | GPA: ' || TO_CHAR(v_gpa, 'FM990.00') || 
                             ' | Enrolled: ' || TO_CHAR(v_enroll_date, 'YYYY-MM-DD'));
    END LOOP;

    DBMS_OUTPUT.PUT_LINE('------------------------------------------------------------');
    DBMS_OUTPUT.PUT_LINE('Total rows fetched: ' || v_cursor%ROWCOUNT);
    CLOSE v_cursor;
EXCEPTION
    WHEN OTHERS THEN
        IF v_cursor%ISOPEN THEN
            CLOSE v_cursor;
        END IF;
        RAISE;
END;
/
```

#### Verification & Outputs for All 4 Cases

##### Case 1: `HONOURS` (17 Students Fetched)
```text
============================================================
REPORT: HONOURS
============================================================
 1. [1005] Emma Davis           | GPA: 3.90 | Enrolled: 2024-09-01
 2. [1011] Kate Thomas          | GPA: 3.90 | Enrolled: 2023-09-01
 3. [1019] Sara Robinson        | GPA: 3.90 | Enrolled: 2023-09-01
 4. [1029] Chloe Lopez          | GPA: 3.90 | Enrolled: 2024-09-01
 5. [1041] Opal Turner          | GPA: 3.90 | Enrolled: 2024-09-01
 6. [1001] Alice Johnson        | GPA: 3.80 | Enrolled: 2023-09-01
 7. [1013] Mia Martin           | GPA: 3.80 | Enrolled: 2024-09-01
 8. [1023] Wendy Walker         | GPA: 3.80 | Enrolled: 2023-09-01
 9. [1035] Iris Gonzalez        | GPA: 3.80 | Enrolled: 2023-09-01
10. [1047] Unity Collins        | GPA: 3.80 | Enrolled: 2023-09-01
11. [1007] Grace Wilson         | GPA: 3.70 | Enrolled: 2023-09-01
12. [1015] Olivia Perez         | GPA: 3.70 | Enrolled: 2023-09-01
13. [1025] Yara Allen           | GPA: 3.70 | Enrolled: 2024-09-01
14. [1031] Ella Scott           | GPA: 3.70 | Enrolled: 2023-09-01
15. [1037] Kara Carter          | GPA: 3.70 | Enrolled: 2024-09-01
16. [1043] Queenie Campbell     | GPA: 3.70 | Enrolled: 2023-09-01
17. [1049] Willow Sanchez       | GPA: 3.70 | Enrolled: 2024-09-01
------------------------------------------------------------
Total rows fetched: 17
```

##### Case 2: `PROBATION` (8 Students Fetched)
```text
============================================================
REPORT: PROBATION
============================================================
 1. [1016] Paul Thompson        | GPA: 2.70 | Enrolled: 2024-01-15
 2. [1010] Jack Anderson        | GPA: 2.80 | Enrolled: 2023-09-01
 3. [1028] Ben Wright           | GPA: 2.80 | Enrolled: 2024-01-15
 4. [1040] Nick Roberts         | GPA: 2.80 | Enrolled: 2024-01-15
 5. [1004] David Green          | GPA: 2.90 | Enrolled: 2024-01-15
 6. [1022] Victor Lewis         | GPA: 2.90 | Enrolled: 2023-09-01
 7. [1034] Hugo Baker           | GPA: 2.90 | Enrolled: 2023-09-01
 8. [1046] Tyler Edwards        | GPA: 2.90 | Enrolled: 2023-09-01
------------------------------------------------------------
Total rows fetched: 8
```

##### Case 3: `NEW_INTAKE` (12 Students Fetched)
```text
============================================================
REPORT: NEW_INTAKE
============================================================
 1. [1005] Emma Davis           | GPA: 3.90 | Enrolled: 2024-09-01
 2. [1009] Ivy Taylor           | GPA: 3.60 | Enrolled: 2024-09-01
 3. [1013] Mia Martin           | GPA: 3.80 | Enrolled: 2024-09-01
 4. [1017] Quinn Garcia         | GPA: 3.50 | Enrolled: 2024-09-01
 5. [1021] Uma Rodriguez        | GPA: 3.60 | Enrolled: 2024-09-01
 6. [1025] Yara Allen           | GPA: 3.70 | Enrolled: 2024-09-01
 7. [1029] Chloe Lopez          | GPA: 3.90 | Enrolled: 2024-09-01
 8. [1033] Gina Adams           | GPA: 3.60 | Enrolled: 2024-09-01
 9. [1037] Kara Carter          | GPA: 3.70 | Enrolled: 2024-09-01
10. [1041] Opal Turner          | GPA: 3.90 | Enrolled: 2024-09-01
11. [1045] Sophia Evans         | GPA: 3.60 | Enrolled: 2024-09-01
12. [1049] Willow Sanchez       | GPA: 3.70 | Enrolled: 2024-09-01
------------------------------------------------------------
Total rows fetched: 12
```

##### Case 4: `INVALID_TYPE` (Unknown Report Case)
```text
Unknown report type: INVALID_TYPE
```

---

## 9. Section F: FOR UPDATE and WHERE CURRENT OF

### Task F1: Score Curve for Introduction to Programming

#### Requirement
The instructor of course 101 has approved a curve: every graded score below 80 gets 3 extra points (never above 100), and its letter grade is recalculated with the scale from Assignment 2 (90 and above A, 80 to 89.99 B, 70 to 79.99 C, 60 to 69.99 D, below 60 F). Declare a cursor over the graded enrollments of course 101 with a score below 80, using `FOR UPDATE OF score, grade`. In a cursor `FOR` loop, apply the curve with `UPDATE ... WHERE CURRENT OF`, and print each change as shown below. After the loop print the number of enrollments curved, then `ROLLBACK`. In a comment, explain what `FOR UPDATE` protects against and when the row locks are released.

#### Solution Code
```sql
DECLARE
    CURSOR cur_curve IS
        SELECT student_id, score, grade
        FROM enrollments
        WHERE course_id = 101
          AND score IS NOT NULL
          AND score < 80
        FOR UPDATE OF score, grade;
        
    v_new_score enrollments.score%TYPE;
    v_new_grade enrollments.grade%TYPE;
    v_count     NUMBER := 0;
BEGIN
    FOR r IN cur_curve LOOP
        v_new_score := LEAST(r.score + 3, 100);
        
        IF v_new_score >= 90 THEN
            v_new_grade := 'A';
        ELSIF v_new_score >= 80 THEN
            v_new_grade := 'B';
        ELSIF v_new_score >= 70 THEN
            v_new_grade := 'C';
        ELSIF v_new_score >= 60 THEN
            v_new_grade := 'D';
        ELSE
            v_new_grade := 'F';
        END IF;
        
        UPDATE enrollments
        SET score = v_new_score,
            grade = v_new_grade
        WHERE CURRENT OF cur_curve;
        
        v_count := v_count + 1;
        DBMS_OUTPUT.PUT_LINE('Student ' || r.student_id || ': ' || 
                             TO_CHAR(r.score, 'FM990.0') || ' (' || r.grade || ') -> ' || 
                             TO_CHAR(v_new_score, 'FM990.0') || ' (' || v_new_grade || ')');
    END LOOP;
    
    DBMS_OUTPUT.PUT_LINE('------------------------------------------------------------');
    DBMS_OUTPUT.PUT_LINE('Number of enrollments curved: ' || v_count);
    ROLLBACK;
    DBMS_OUTPUT.PUT_LINE('Changes successfully rolled back.');
END;
/
```

#### Conceptual Explanation: Concurrency & Lock Management
> **What FOR UPDATE protects against:**
> The `FOR UPDATE` clause issues exclusive row-level locks on candidate rows matching the `WHERE` condition when the cursor query is opened. This prevents lost updates, dirty reads, and non-repeatable reads caused by concurrent database sessions attempting to update or delete these same enrollment rows while the PL/SQL program is reading, recalculating, and applying the curved scores.
>
> **When the row locks are released:**
> Row locks acquired by `FOR UPDATE` are held until the transaction explicitly terminates through a `COMMIT` or `ROLLBACK` statement (or when the session disconnects). Merely closing the cursor does **not** release row locks.
>
> **Impact of COMMIT vs. ROLLBACK:**
> If `COMMIT` had been executed instead of `ROLLBACK`, the curved scores (+3 points) and upgraded letter grades for students 1008, 1040, and 1046 would have been permanently saved to disk, corrupting the baseline dataset for future assignment tasks.

#### Verification & Output
```text
Student 1008: 78.5 (B) -> 81.5 (B)
Student 1040: 72.5 (C) -> 75.5 (C)
Student 1046: 75.0 (C) -> 78.0 (C)
------------------------------------------------------------
Number of enrollments curved: 3
Changes successfully rolled back.
```

---

## 10. Section G: Combined Challenge

### Task G1: Computer Science Course Performance Report

#### Requirement
Write a single anonymous block that produces a performance report for every course offered by the Computer Science department. The block must use:
- an explicit outer cursor (`OPEN`, `FETCH`, `CLOSE`) over the Computer Science courses, in `course_code` order;
- an inner cursor with a parameter (`p_course_id`), processed with a cursor `FOR` loop, over that course's enrollments;
- a `CASE` that labels each course `'Strong'` (average score 85 or above), `'Satisfactory'` (75 to 84.99) or `'Needs Attention'` (below 75), and `'No results yet'` if nothing is graded.

For each course, print the course code and name, instructor, enrolled students versus max_students, the number graded, the minimum, maximum and average score, the label, and the names of the students scoring below the course average. After the last course, print a summary with the number of courses processed, the course with the highest average score and the total number of below-average students found. Compute all figures inside the loops; do not use a separate aggregate query.

#### Solution Code
```sql
DECLARE
    -- Explicit outer cursor over CS courses in course_code order
    CURSOR cur_cs_courses IS
        SELECT course_id, course_code, course_name, instructor, max_students
        FROM courses
        WHERE department = 'Computer Science'
        ORDER BY course_code;
        
    -- Inner parameterized cursor over enrollments for a given course
    CURSOR cur_course_enrollments (p_course_id courses.course_id%TYPE) IS
        SELECT s.first_name || ' ' || s.last_name AS full_name,
               e.score
        FROM enrollments e
        JOIN students s ON e.student_id = s.student_id
        WHERE e.course_id = p_course_id;

    v_course_rec        cur_cs_courses%ROWTYPE;
    
    -- Course-level statistics (calculated strictly inside loops)
    v_enrolled_count    NUMBER;
    v_graded_count      NUMBER;
    v_sum_score         NUMBER;
    v_min_score         NUMBER;
    v_max_score         NUMBER;
    v_avg_score         NUMBER;
    v_label             VARCHAR2(30);
    v_below_count_crs   NUMBER;
    
    -- Department-wide summary accumulators
    v_courses_processed NUMBER := 0;
    v_highest_avg_score NUMBER := -1;
    v_highest_course    VARCHAR2(150);
    v_total_below_avg   NUMBER := 0;
BEGIN
    OPEN cur_cs_courses;
    LOOP
        FETCH cur_cs_courses INTO v_course_rec;
        EXIT WHEN cur_cs_courses%NOTFOUND;
        
        v_courses_processed := v_courses_processed + 1;
        
        -- Reset course-level metrics
        v_enrolled_count  := 0;
        v_graded_count    := 0;
        v_sum_score       := 0;
        v_min_score       := NULL;
        v_max_score       := NULL;
        v_avg_score       := NULL;
        v_below_count_crs := 0;
        
        -- First pass: compute enrollment, graded count, score sum, min, max
        FOR r IN cur_course_enrollments(v_course_rec.course_id) LOOP
            v_enrolled_count := v_enrolled_count + 1;
            
            IF r.score IS NOT NULL THEN
                v_graded_count := v_graded_count + 1;
                v_sum_score    := v_sum_score + r.score;
                
                IF v_min_score IS NULL OR r.score < v_min_score THEN
                    v_min_score := r.score;
                END IF;
                
                IF v_max_score IS NULL OR r.score > v_max_score THEN
                    v_max_score := r.score;
                END IF;
            END IF;
        END LOOP;
        
        -- Categorize course performance using CASE
        IF v_graded_count = 0 THEN
            v_label := 'No results yet';
        ELSE
            v_avg_score := ROUND(v_sum_score / v_graded_count, 2);
            v_label := CASE 
                WHEN v_avg_score >= 85 THEN 'Strong'
                WHEN v_avg_score >= 75 THEN 'Satisfactory'
                ELSE 'Needs Attention'
            END;
            
            IF v_avg_score > v_highest_avg_score THEN
                v_highest_avg_score := v_avg_score;
                v_highest_course    := v_course_rec.course_code || ' - ' || v_course_rec.course_name;
            END IF;
        END IF;
        
        -- Display course performance details
        DBMS_OUTPUT.PUT_LINE('======================================================================');
        DBMS_OUTPUT.PUT_LINE('Course       : ' || v_course_rec.course_code || ' - ' || v_course_rec.course_name);
        DBMS_OUTPUT.PUT_LINE('Instructor   : ' || v_course_rec.instructor);
        DBMS_OUTPUT.PUT_LINE('Enrollment   : ' || v_enrolled_count || ' / ' || v_course_rec.max_students || ' students');
        DBMS_OUTPUT.PUT_LINE('Graded Count : ' || v_graded_count);
        
        IF v_graded_count > 0 THEN
            DBMS_OUTPUT.PUT_LINE('Scores       : Min = ' || TO_CHAR(v_min_score, 'FM990.0') || 
                                 ' | Max = ' || TO_CHAR(v_max_score, 'FM990.0') || 
                                 ' | Avg = ' || TO_CHAR(v_avg_score, 'FM990.00'));
            DBMS_OUTPUT.PUT_LINE('Performance  : ' || v_label);
            DBMS_OUTPUT.PUT_LINE('Students Below Course Average (Avg = ' || TO_CHAR(v_avg_score, 'FM990.00') || '):');
            
            -- Second pass: list individual students scoring below course average
            FOR r IN cur_course_enrollments(v_course_rec.course_id) LOOP
                IF r.score IS NOT NULL AND r.score < v_avg_score THEN
                    v_below_count_crs := v_below_count_crs + 1;
                    v_total_below_avg := v_total_below_avg + 1;
                    DBMS_OUTPUT.PUT_LINE('  * ' || RPAD(r.full_name, 22) || ' (Score: ' || TO_CHAR(r.score, 'FM990.0') || ')');
                END IF;
            END LOOP;
            
            IF v_below_count_crs = 0 THEN
                DBMS_OUTPUT.PUT_LINE('  (None - all graded students scored at or above average)');
            END IF;
        ELSE
            DBMS_OUTPUT.PUT_LINE('Scores       : N/A');
            DBMS_OUTPUT.PUT_LINE('Performance  : ' || v_label);
            DBMS_OUTPUT.PUT_LINE('Students Below Course Average: None (no graded enrollments)');
        END IF;
        DBMS_OUTPUT.PUT_LINE(' ');
    END LOOP;
    CLOSE cur_cs_courses;
    
    -- Print overall department summary
    DBMS_OUTPUT.PUT_LINE('======================================================================');
    DBMS_OUTPUT.PUT_LINE('DEPARTMENT SUMMARY (COMPUTER SCIENCE)');
    DBMS_OUTPUT.PUT_LINE('======================================================================');
    DBMS_OUTPUT.PUT_LINE('Total Courses Processed        : ' || v_courses_processed);
    DBMS_OUTPUT.PUT_LINE('Course with Highest Average    : ' || v_highest_course || ' (' || TO_CHAR(v_highest_avg_score, 'FM990.00') || ')');
    DBMS_OUTPUT.PUT_LINE('Total Below-Average Students   : ' || v_total_below_avg);
    DBMS_OUTPUT.PUT_LINE('======================================================================');
EXCEPTION
    WHEN OTHERS THEN
        IF cur_cs_courses%ISOPEN THEN
            CLOSE cur_cs_courses;
        END IF;
        RAISE;
END;
/
```

#### Verification & Output
```text
======================================================================
Course       : CS101 - Introduction to Programming
Instructor   : Dr. Johnson
Enrollment   : 10 / 35 students
Graded Count : 10
Scores       : Min = 72.5 | Max = 95.0 | Avg = 82.50
Performance  : Satisfactory
Students Below Course Average (Avg = 82.50):
  * Henry Moore            (Score: 78.5)
  * Tom Clark              (Score: 80.5)
  * Dan Hill               (Score: 82.0)
  * Nick Roberts           (Score: 72.5)
  * Tyler Edwards          (Score: 75.0)
 
======================================================================
Course       : CS201 - Database Management Systems
Instructor   : Dr. Smith
Enrollment   : 9 / 30 students
Graded Count : 9
Scores       : Min = 70.0 | Max = 93.5 | Avg = 87.22
Performance  : Strong
Students Below Course Average (Avg = 87.22):
  * Jack Anderson          (Score: 70.0)
  * Leo Jackson            (Score: 86.5)
  * Unity Collins          (Score: 86.0)
 
======================================================================
Course       : CS202 - PL/SQL Programming
Instructor   : Dr. Brown
Enrollment   : 10 / 25 students
Graded Count : 8
Scores       : Min = 72.0 | Max = 94.0 | Avg = 86.06
Performance  : Strong
Students Below Course Average (Avg = 86.06):
  * David Green            (Score: 72.0)
  * Quinn Garcia           (Score: 86.0)
  * Victor Lewis           (Score: 81.0)
  * Finn Green             (Score: 84.5)
 
======================================================================
Course       : CS301 - Data Structures
Instructor   : Dr. Wilson
Enrollment   : 6 / 30 students
Graded Count : 6
Scores       : Min = 79.5 | Max = 91.0 | Avg = 84.25
Performance  : Satisfactory
Students Below Course Average (Avg = 84.25):
  * Bob Smith              (Score: 80.0)
  * Frank Miller           (Score: 84.0)
  * Noah Lee               (Score: 79.5)
  * Willow Sanchez         (Score: 84.0)
 
======================================================================
Course       : CS302 - Web Development
Instructor   : Dr. Davis
Enrollment   : 6 / 35 students
Graded Count : 6
Scores       : Min = 76.0 | Max = 91.5 | Avg = 86.08
Performance  : Strong
Students Below Course Average (Avg = 86.08):
  * David Green            (Score: 85.5)
  * Xavier Hall            (Score: 83.0)
  * Hugo Baker             (Score: 76.0)
 
======================================================================
Course       : CS401 - Algorithms
Instructor   : Dr. Miller
Enrollment   : 4 / 25 students
Graded Count : 4
Scores       : Min = 71.5 | Max = 92.0 | Avg = 83.63
Performance  : Satisfactory
Students Below Course Average (Avg = 83.63):
  * Frank Miller           (Score: 81.5)
  * Paul Thompson          (Score: 71.5)
 
======================================================================
Course       : CS402 - Software Engineering
Instructor   : Dr. Garcia
Enrollment   : 4 / 30 students
Graded Count : 3
Scores       : Min = 74.0 | Max = 85.5 | Avg = 80.50
Performance  : Satisfactory
Students Below Course Average (Avg = 80.50):
  * Zack Young             (Score: 74.0)
 
======================================================================
Course       : CS403 - Computer Networks
Instructor   : Dr. Martinez
Enrollment   : 4 / 28 students
Graded Count : 4
Scores       : Min = 75.0 | Max = 93.0 | Avg = 85.25
Performance  : Strong
Students Below Course Average (Avg = 85.25):
  * Henry Moore            (Score: 75.0)
  * Amy King               (Score: 85.0)
 
======================================================================
Course       : CS404 - Operating Systems
Instructor   : Dr. Anderson
Enrollment   : 3 / 30 students
Graded Count : 2
Scores       : Min = 73.5 | Max = 80.0 | Avg = 76.75
Performance  : Satisfactory
Students Below Course Average (Avg = 76.75):
  * Ben Wright             (Score: 73.5)
 
======================================================================
Course       : CS501 - Machine Learning
Instructor   : Dr. Thomas
Enrollment   : 2 / 20 students
Graded Count : 2
Scores       : Min = 93.0 | Max = 94.5 | Avg = 93.75
Performance  : Strong
Students Below Course Average (Avg = 93.75):
  * Maya Perez             (Score: 93.0)
 
======================================================================
DEPARTMENT SUMMARY (COMPUTER SCIENCE)
======================================================================
Total Courses Processed        : 10
Course with Highest Average    : CS501 - Machine Learning (93.75)
Total Below-Average Students   : 26
======================================================================
```

---
