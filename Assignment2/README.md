# PL/SQL Assignment 2 – PL/SQL Fundamentals

**Student Name:** RWANGABWOBA IGIRANEZA Marie Paul
**Student ID:** 28210
**Course:** Database Development with PL/SQL

---

## 1. Overview

This assignment helped me practice the basic concepts of PL/SQL. I worked with variables, `%TYPE`, `%ROWTYPE`, `SELECT INTO`, conditions, `CASE` statements, loops, exception handling, and `DBMS_OUTPUT`.

For each task, I wrote the code, tested it in Oracle, checked the output, and corrected errors when necessary.

---

## 2. Approach Used

For each task, I:

1. Read the question and identified the PL/SQL concept required.
2. Wrote the SQL or PL/SQL code.
3. Ran it in Oracle and checked the result.
4. Fixed any errors that appeared.
5. Recorded the final output and what I learned.

The main concepts used were:

* Variables and data types
* `%TYPE`
* `%ROWTYPE`
* `SELECT INTO`
* `IF / ELSIF / ELSE`
* `CASE`
* Loops
* Cursors
* Exception handling
* `DBMS_OUTPUT`

---

# Section A: SQL Recap

## Task A1(a): Department Statistics

### Approach

I used a `LEFT JOIN` between departments and employees so that departments without employees would still appear. I used a correlated subquery to count the courses for each department.

### Testing and Observation

The query returned **6 departments**. The English department also appeared even though it had no employees, with its employee count and salary values showing as zero.

The correlated subquery helped me avoid getting incorrect results from joining both employees and courses.

---

## Task A1(b): Departments Over Budget

### Approach

I used `SUM()` to calculate the total salary for each department and `HAVING` to show only departments whose salary bill was greater than their budget.

### Testing and Observation

**Computer Science** was the only department over budget.

* Total salary bill: **RWF 1,147,000**
* Budget: **RWF 750,000**
* Amount over budget: **RWF 397,000**

---

# Section B: Variables, %TYPE and %ROWTYPE

## Task B1: Variables and DBMS_OUTPUT

### Approach

I created variables for the course name, credits, semester start date, and a Boolean value. I then used an `IF` statement to check if the course was considered heavy.

### Testing and Observation

I learned that `DBMS_OUTPUT.PUT_LINE` cannot directly display a Boolean value. I therefore used an `IF` statement to display it as `TRUE` or `FALSE`.

---

## Task B2: SELECT INTO and %TYPE

### Approach

I used `%TYPE` so the variables would have the same data types as the columns in the `courses` table. I then used `SELECT INTO` to retrieve course 110.

### Testing and Observation

The block successfully retrieved the course information. Since the maximum number of students was **25**, it displayed:

> Limited seats available!

Using `%TYPE` also made the variable declarations easier.

---

## Task B3: %ROWTYPE

### Approach

I used `%ROWTYPE` to store the complete employee record for employee 22. I then used `MONTHS_BETWEEN` to calculate the employee's years of service.

### Testing and Observation

The block successfully retrieved employee 22, Amy, and calculated her years of service.

I found `%ROWTYPE` useful because it allows a complete row to be stored in one variable.

---

## Task B4: Average Score per Student

### Approach

I used an `INNER JOIN` between the `students` and `enrollments` tables and filtered using `WHERE e.score IS NOT NULL`. I grouped the results by student details and used `ROUND(AVG(e.score), 1)` to calculate the average score.

### Testing and Observation

The query ran without errors but returned **0 rows**. I investigated by running a quick `COUNT(*)` query and discovered that all scores in the `enrollments` table were `NULL`.

Therefore, the query logic was correct, but there was no data available to calculate an average.

---

## Task B5: Highest, Lowest, and Average GPA

### Approach

I used `MAX()`, `MIN()`, and `AVG()` in one `SELECT` statement. I used `ROUND(AVG(gpa), 2)` to round the average GPA to two decimal places.

### Testing and Observation

The query returned **1 row**. The highest GPA was **3.9**, the lowest was **2.7**, and the average was **3.39** across all 50 students.

---

# Section C: IF / ELSIF / ELSE

## Task C1: Employee Commission Checker

### Approach

I used `IF / ELSIF / ELSE` to classify the employee based on salary and commission. I also used `NVL()` so that a missing commission would be treated as zero.

### Testing and Observation

The conditions worked correctly for employee 1. I also learned how `NVL()` can prevent a `NULL` value from affecting a calculation.

---

## Task C2: Course Availability Check

### Approach

I retrieved the maximum capacity and current enrollment for course 103. I then used `IF / ELSIF / ELSE` to compare the enrollment with the course capacity.

### Testing and Observation

The enrollment was compared with the required percentage ranges and the course was placed in the correct availability category.

---

## Task C3: Student Age Check

### Approach

The assignment required student ID **1020**, but it was not available in my database. I therefore tested the logic using student ID **1051** and added a `NO_DATA_FOUND` exception handler.

### Testing and Observation

The block calculated the student's age and enrollment year correctly. It displayed:

* **Traditional student age**
* **First-year cohort (2023)**

The exception handler also allowed the program to show a message instead of stopping when a student was not found.

---

# Section D: CASE Statements

## Task D1: Score to Grade Conversion

### Approach

I used a searched `CASE` statement to convert the score into a letter grade. I checked for `NULL` first so that missing scores would show as **Not yet graded**.

### Testing and Observation

The `CASE` statement returned the correct grade. I also compared the calculated grade with the stored grade in the database.

---

## Task D2: Department Building Codes

### Approach

I used a simple `CASE` statement to assign a building code based on the department name. I also used a searched `CASE` statement to classify the department budget.

### Testing and Observation

I learned the difference between the two types of `CASE`. A simple `CASE` is useful when comparing one value with several possible values, while a searched `CASE` is useful for conditions and ranges.

---

## Task D3: Job Title Rank

### Approach

I used a searched `CASE` statement to assign a rank based on the employee's job title. I also used `LIKE` to identify titles containing words such as `Developer`, `Engineer`, `Admin`, or `Coordinator`.

### Testing and Observation

The block gave **Nina Professor** a rank of **3 – Junior Academic** and showed that she was **not eligible for promotion yet**.

---

# Section E: Loops

## Task E1: Basic LOOP Tuition Fee Calculator

### Approach

I used a basic `LOOP` with an `EXIT WHEN` condition. The loop continued adding course credits and tuition until the total reached at least 15 credits or the course ID passed 115.

### Testing and Observation

The loop successfully calculated the running total of credits and tuition. This helped me understand how a basic PL/SQL loop stops when a condition is reached.

---

## Task E2: WHILE Loop Department Salary Report

### Approach

I created an explicit cursor for the Computer Science employees and used a `WHILE` loop with `%FOUND` to process each employee.

The loop calculated:

* Total employees
* Total salary bill
* Average salary
* High earners
* Low earners
* Highest-paid employee

### Testing and Observation

This task was more challenging because it combined a cursor with a `WHILE` loop. The loop processed the employees one by one and calculated the required salary information.

---

## Task E3: FOR Loop Academic Performance Table

### Approach

The assignment required a numeric `FOR` loop from student IDs **1001 to 1010**. I kept the required range and added exception handling for students who were not found.

### Testing and Observation

The required student IDs were not available in my database, which caused `NO_DATA_FOUND` for the missing records. The exception handling allowed the loop to continue instead of stopping.

The loop still ran from **1001 to 1010**, but no student records were printed.

---

# Section F: Combined Challenge

## Task F1: Employee Profile Report

### Approach

I used `%ROWTYPE` to retrieve Tom Engineer's complete employee record. I then combined `IF / ELSIF / ELSE`, `CASE`, calculations, and a `FOR` loop.

### Testing and Observation

The block classified Tom Engineer as **Senior Staff**, assigned **Pay Grade 3**, and recommended a **10% raise to RWF 88,000**.

The `FOR` loop also showed that he has **15 colleagues**, the highest salary is **RWF 102,000**, and **2 colleagues earn more than him**.

---

# Section G: SQL

## Task G1: SQL Query Matching E2 Report

### Approach

I created a normal SQL query to produce a similar summary to the PL/SQL report in E2. I used aggregate functions such as `COUNT`, `SUM`, and `AVG`, together with `CASE` expressions and subqueries.

### Testing and Observation

I initially received an `ORA-00937: not a single-group group function` error because of the way the aggregate functions and subquery were used.

I resolved this by adding `GROUP BY department` at the end of the query. The SQL query then returned the same figures as the E2 report in a single row.

From this comparison, I learned that SQL is shorter and more direct for simple aggregations, while PL/SQL is more useful for row-by-row processing and custom logic.

---

## 3. Lessons Learned

* **SQL vs PL/SQL:** I learned that SQL is shorter and more direct for simple aggregations. PL/SQL is more useful when row-by-row calculations or programming logic are needed.
* **Exception Handling:** I learned not to assume that data always exists. `NO_DATA_FOUND` handling helped my program continue when an ID was missing.
* **Not Hardcoding Values:** The example IDs in the assignment did not match my database, so I had to check my own tables and use the available data.
* **Using `%TYPE` and `%ROWTYPE:** These made my code cleaner because I did not have to manually define the data types for database values.

---

## 4. Challenges Faced

### Missing Data in My Database

The biggest challenge was the `ORA-01403: no data found` error. The assignment used student 1020 and students 1001–1010, but these IDs were not available in my database.

For Task C3, I checked the `STUDENTS` table, found a valid ID (**1051**), and used it instead. For Task E3, I used a nested `BEGIN...EXCEPTION` block so the loop could continue when an ID was missing.

### ORA-00937 Error in Task G1

When I first wrote the query for G1, I received the `ORA-00937: not a single-group group function` error.

I learned that aggregate functions such as `COUNT`, `SUM`, and `AVG` must be used correctly with non-aggregated values. I fixed the query by adding `GROUP BY department`.

### Printing Booleans

In Task B1, I discovered that `DBMS_OUTPUT.PUT_LINE` cannot print a `BOOLEAN` variable directly. I used an `IF` statement to convert it into `TRUE` or `FALSE` before printing.

---

## 5. Conclusion

This assignment helped me practice PL/SQL fundamentals using an Oracle database. I worked with variables, `%TYPE`, `%ROWTYPE`, `IF` statements, `CASE` statements, loops, cursors, and exception handling.

I also tested each block in Oracle SQL Developer and checked the results. Some tasks were affected by the data available in my database, such as missing IDs and `NULL` scores. Instead of changing the data just to get a different result, I documented the issue and adjusted my code where necessary.

Overall, the assignment gave me practical experience in writing, testing, and correcting PL/SQL code.

---

## 6. Tools Used

* Oracle Database
* Oracle SQL Developer
* SQL
* PL/SQL
* DBMS_OUTPUT
* Git
* GitHub
* Markdown
