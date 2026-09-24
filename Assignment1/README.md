# Section A – Basic SELECT Queries

## A1 – Students with GPA 3.5 or Higher

### Testing Process

I wrote a `SELECT` statement to retrieve only the required columns: `first_name`, `last_name`, `gpa`, and `email`.

I used a `WHERE` clause with the `>=` comparison operator to filter for students with a GPA of **3.5 or higher**.

Finally, I used:

```sql
ORDER BY gpa DESC
```

to sort the results from the highest GPA to the lowest GPA.

I also included the GPA in the output so that I could easily verify the filtering and sorting.

### What I Observed

I executed the query in **SQL Developer**.

- The query returned **25 rows**.
- I checked the bottom row and confirmed that it had a GPA of exactly **3.5**.
- I checked the top row and confirmed that it had the highest GPA in the list.
- The query completed without any syntax errors.



## A2 – Computer Science Courses with 4 Credits

### Testing Process

I wrote a `SELECT` statement to retrieve `course_name`, `course_code`, and `instructor`.

I used a `WHERE` clause with the `AND` logical operator to filter for courses where:

- The department is **Computer Science**
- The credits are exactly **4**

### What I Observed

I executed the query in SQL Developer.

- The query returned **5 rows**.
- I checked the course codes, which included `CS201`, `CS301`, `CS401`, `CS404`, and `CS501`.
- The course codes confirmed that the returned courses belonged to the Computer Science department.
- The query completed without any syntax errors.
- The query took approximately **0.038 seconds**.



## A3 – Student Standing Using CASE

### Testing Process

I used a `SELECT` statement to retrieve the student's `first_name` and `last_name`.

To create the new `standing` column, I used a `CASE` statement.

The conditions were:

- GPA `>= 3.7` → **Honors**
- GPA `>= 3.0` and GPA `< 3.7` → **Good**
- GPA below `3.0` → **Probation**

I ended the `CASE` expression with:

```sql
END AS standing
```

This logic follows the **CASE expression** concept from the Week 2 notes.

### What I Observed

I executed the query in SQL Developer.

- The query returned **50 rows**.
- This confirmed that every student was reported.
- **Opal Turner** was labeled `Honors`.
- **Maya Perez** was labeled `Good`.
- **Nick Roberts** was labeled `Probation`.
- The query completed without any syntax errors.



## A4 – Email Domain and Enrollment Date Filtering

### Testing Process

I used a `SELECT` statement to retrieve `first_name`, `last_name`, and `enrollment_date`.

I used the `LIKE` operator with:

```sql
LIKE '%@email.com'
```

to match the required email domain.

I combined this with the `AND` operator and:

```sql
enrollment_date >= DATE '2024-01-01'
```

Finally, I used:

```sql
ORDER BY enrollment_date ASC
```

to sort the results from the earliest enrollment date to the latest.

### What I Observed

I executed the query in SQL Developer.

- The query returned **25 rows**.
- The query took approximately **0.028 seconds**.
- I checked the `ENROLLMENT_DATE` column and saw dates such as `01-SEP-24`.
- The results were sorted from the earliest date to the latest date.
- The query completed without any syntax errors.



# Section B – Aggregate Functions

## B1 – Average Salary by Department

### Testing Process

I used the `AVG()` aggregate function on the `salary` column.

I also used `ROUND(..., 2)` to limit the average salary to two decimal places.

To calculate the average separately for each department, I used:

```sql
GROUP BY department
```

Finally, I used:

```sql
ORDER BY avg_salary DESC
```

to sort the departments from the highest average salary to the lowest.

### What I Observed

I executed the query in SQL Developer.

- The query returned **5 rows**.
- **Mathematics** had the highest average salary at **82500**.
- **Business** had the lowest average salary at **57444.44**.
- Engineering had an average of **69666.67**.
- Computer Science had an average of **71687.5**.
- The `ROUND()` function correctly limited the decimal places.
- The query completed without any syntax errors.



## B2 – Courses with Zero Enrollments

### Testing Process

I used a `LEFT JOIN` between the `courses` and `enrollments` tables so that all courses were included, even if they had no matching enrollments.

I used the `COUNT()` aggregate function to count enrollments and grouped the results by course name.

Finally, I sorted the results by enrollment count in descending order.

### What I Observed

I executed the query in SQL Developer.

- The query returned **15 rows**, representing all 15 courses.
- Courses with zero enrollments were displayed with a count of `0`.
- The courses with the highest number of enrollments were placed at the top.
- **Algorithms** and **Computer Networks** were among the courses with high enrollment counts.



## B3 – Courses with More Than 5 Enrollments

### Testing Process

I used an `INNER JOIN` to combine the `courses` and `enrollments` tables.

I used the `COUNT()` aggregate function to count the number of students enrolled in each course and grouped the results by course name.

To filter the grouped results, I used:

```sql
HAVING COUNT(e.student_id) > 5
```

I used `HAVING` instead of `WHERE` because the condition is applied to an aggregate result.

### What I Observed

I executed the query in SQL Developer.

- The query returned exactly **5 rows**.
- Every course in the output had more than 5 enrollments.
- **Introduction to Programming** had the highest count with **10 enrollments**.
- **Web Development** had the lowest count in the returned list with **7 enrollments**.
- The query completed without any syntax errors.
- The query took approximately **0.024 seconds**.



## B4 – Average Score per Student

### Testing Process

I wrote a query using an `INNER JOIN` between the `students` and `enrollments` tables.

I used:

```sql
WHERE e.score IS NOT NULL
```

to remove records where the score was `NULL`.

I then grouped the results by student details and used:

```sql
ROUND(AVG(e.score), 1)
```

to calculate the average score.

### What I Observed

The query ran without errors but returned **0 rows**.

To investigate the result, I ran:

```sql
SELECT COUNT(*)
FROM enrollments
WHERE score IS NOT NULL;
```

The result was **0**.

This confirmed that all scores in the sample enrollment data were `NULL` in my database instance. Therefore, the query logic is correct, but it returned no rows because there was no non-`NULL` score data available to calculate an average.



## B5 – Highest, Lowest, and Average GPA

### Testing Process

I used three aggregate functions in one `SELECT` statement:

- `MAX()` to find the highest GPA
- `MIN()` to find the lowest GPA
- `AVG()` to calculate the average GPA

I used:

```sql
ROUND(AVG(gpa), 2)
```

to round the average GPA to two decimal places.

I also used aliases such as `highest_gpa`, `lowest_gpa`, and `avg_gpa` to make the output easier to understand.

### What I Observed

I executed the query in SQL Developer.

- The query returned exactly **1 row**.
- Highest GPA = **3.9**
- Lowest GPA = **2.7**
- Average GPA = **3.39**
- These values were calculated across all 50 students.
- The query completed without any syntax errors.
- The query took approximately **0.109 seconds**.



# Section C – JOIN Queries

## C1 – INNER JOIN Across Three Tables

### Testing Process

I used two `INNER JOIN` operations to connect the `enrollments`, `students`, and `courses` tables.

I used the Oracle string concatenation operator `||` to combine the student's first and last name into a `full_name` column.

### What I Observed

The query ran without syntax errors but returned **0 rows**.

This means that the join did not find matching IDs between the `enrollments` table and the `students` and `courses` tables in my database instance.

The query logic is correct, but the data in the tables has mismatched IDs.



## C2 – Courses and Department Budgets

### Testing Process

I used a `LEFT JOIN` between the `courses` and `departments` tables, matching:

```text
courses.department = departments.department_name
```

This ensures that every course is returned, even if it does not have a matching department budget.

### What I Observed

I executed the query in SQL Developer.

- The query returned exactly **15 rows**.
- Computer Science courses showed a budget of **750000**.
- Mathematics showed a budget of **450000**.
- English Composition showed a budget of **300000**.
- The query completed without any syntax errors.



## C3 – Employee and Manager Self-Join

### Testing Process

I used a `LEFT JOIN` to self-join the `employees` table by matching:

```text
e.manager_id = m.employee_id
```

To handle employees without managers, I initially used:

```sql
NVL(m.first_name || ' ' || m.last_name, 'No Manager')
```

### What I Observed

The query returned **40 rows**.

However, employees without managers, such as **John Manager** and **Emma Coordinator**, had a blank value instead of `No Manager`.

I fixed the query by applying `NVL()` to each individual column:

```sql
NVL(m.first_name, 'No') || ' ' || NVL(m.last_name, 'Manager')
```

After re-running the query, the output correctly displayed `No Manager` for employees without managers.

The query completed without syntax errors.



## C4 – Students with No Enrollments

### Testing Process

I used a `LEFT JOIN` between the `students` and `enrollments` tables and filtered using:

```sql
WHERE e.student_id IS NULL
```

to find students with no matching enrollment records.

### What I Observed

The query returned **all 50 students**.

The `enrollments` table contained **75 rows**, but the student IDs did not match any IDs in the `students` table.

Therefore, the `LEFT JOIN` correctly produced `NULL` for every student, resulting in all 50 students being returned.



## C5 – Department Managers and Employee Counts

### Testing Process

I used two `LEFT JOIN` operations on the `employees` table.

The first join matches department managers using:

```text
departments.manager_id = employees.employee_id
```

The second join matches departments with employees using:

```text
departments.department_name = employees.department
```

I used `COUNT(e.employee_id)` with `GROUP BY` to get the employee count for each department.

I also used:

```sql
NVL(m.first_name, 'No') || ' ' || NVL(m.last_name, 'Manager')
```

to handle departments without a manager.

### What I Observed

I executed the query in SQL Developer.

- The query returned exactly **6 rows**, representing the 6 departments.
- The **English** department correctly displayed `No Manager`.
- Computer Science had the highest count with **16 employees**.
- English had **0 employees**.
- The query completed without any syntax errors.



# Section D – Subqueries

## D1 – Students in PL/SQL Programming

### Testing Process

I used a nested subquery.

The innermost subquery retrieves the `course_id` for `CS202`.

The middle subquery uses that ID to find all `student_id` values in the `enrollments` table.

The outer query uses:

```sql
WHERE student_id IN (...)
```

to filter the `students` table.

I also used the `||` operator to concatenate the first and last names.

### What I Observed

The query ran without syntax errors but returned **0 rows**.

I verified that `CS202` exists in the courses table. The earlier diagnostic check in C1 showed that the IDs in the `enrollments` table do not match the IDs in the `students` table.

Therefore, the `IN` clause found no matching student IDs. The query logic is correct.



## D2 – Courses Above Overall Average Score

### Testing Process

I used a correlated subquery in the `WHERE` clause.

The inner query calculates the average score specifically for each course:

```sql
SELECT AVG(e.score)
FROM enrollments e
WHERE e.course_id = c.course_id
```

It is called a **correlated subquery** because it references `c.course_id` from the outer query.

The outer query then compares each course average with the overall average of all enrollments.

### What I Observed

The query ran successfully and returned **9 rows**.

The output included courses such as:

- Database Management Systems
- PL/SQL Programming
- Computer Networks

The query correctly returned courses whose average score was above the overall average.

The query completed without any syntax errors.



## D3 – Highest Salary per Department

### Testing Process

I used a correlated subquery in the `WHERE` clause.

The inner query finds the maximum salary for the employee's department:

```sql
SELECT MAX(salary)
FROM employees
WHERE department = e.department
```

The outer query then filters for employees whose salary matches that maximum.

I also used the `||` operator to combine the first and last names into an `employee_name` column.

### What I Observed

I executed the query in SQL Developer.

- The query returned exactly **5 rows**.
- **Amy Professor** was the highest-paid employee in Computer Science with a salary of **102000**.
- **Tina Professor** was the highest-paid employee in Mathematics with a salary of **98000**.
- **Laura Professor** was the highest-paid employee in Psychology with a salary of **91000**.
- The query completed without any syntax errors.



## D4 – Courses with No Enrollments

### Testing Process

I used the `NOT IN` operator with a subquery.

The inner query retrieves every course ID that has at least one enrollment:

```sql
SELECT course_id
FROM enrollments
```

The outer query selects courses whose IDs are not in that list.

### What I Observed

The query ran successfully but returned **0 rows**.

I checked the `enrollments` table and found that it contains **75 rows** covering course IDs from **101 through 115**.

Since every course in the `courses` table has at least one corresponding enrollment record, the `NOT IN` condition correctly returned no courses.

The query completed without any syntax errors.



# Section E – Data Definition and Data Manipulation

## E1 – Add advisor_id Column to STUDENTS

### Testing Process

I used the `ALTER TABLE` DDL statement to modify the existing `students` table.

I used the `ADD` clause to create a new column named `advisor_id` with the `NUMBER` data type.

To enforce referential integrity, I added a foreign key constraint using:

```sql
REFERENCES employees(employee_id)
```

### What I Observed

I executed the statement in SQL Developer.

The Script Output confirmed:

```text
Table STUDENTS altered.
```

This confirmed that the column was successfully added to the schema.

The task completed in approximately **1.047 seconds** without any syntax errors.



## E2 – Update Engineering Salaries by 5%

### Testing Process

I used the `UPDATE` statement on the `employees` table.

I used:

```sql
salary = salary * 1.05
```

to increase the salary by 5% for all matching rows.

I used:

```sql
WHERE department = 'Engineering'
```

to make sure only Engineering employees were affected.

### What I Observed

I executed the statement in SQL Developer.

The Script Output confirmed:

```text
6 rows updated.
```

This matches the number of employees in the Engineering department from the earlier C5 results.

The task completed in approximately **0.098 seconds** without any syntax errors.



## E3 – Delete Enrollments with Grade C and Low Scores

### Testing Process

Before deleting the records, I first wrote a `SELECT` statement to verify which rows would be affected:

```sql
SELECT *
FROM enrollments
WHERE status = 'Active'
  AND grade = 'C'
  AND score < 73;
```

After confirming the results, I wrote the `DELETE` statement using the exact same `WHERE` clause.

### What I Observed

The verification `SELECT` returned exactly **5 rows**.

All of them had:

- Grade `C`
- A score between **70 and 72.5**
- Status `Active`

After confirming these were the correct rows, I executed the `DELETE` statement.

The Script Output confirmed:

```text
5 rows deleted.
```

This proved that the `DELETE` matched exactly the rows identified by the verification `SELECT`.

The task completed without any syntax errors.



## E4 – Create honor_roll View

### Testing Process

I used the `CREATE VIEW` DDL statement to create a reusable view named `honor_roll`.

Inside the view definition, I used the `||` operator to concatenate the first and last name into a `full_name` column.

The view also contains `gpa` and `enrollment_date`.

I filtered the view using:

```sql
WHERE gpa >= 3.7
```

and sorted it using:

```sql
ORDER BY gpa DESC
```

To verify the view, I ran:

```sql
SELECT * FROM honor_roll;
```

### What I Observed

I executed the script in SQL Developer.

The Script Output confirmed:

```text
View HONOR_ROLL created.
```

The check query returned exactly **17 rows**.

I verified the filtering and sorting by checking the top row, which showed **Sara Robinson** with a GPA of **3.9**.

The view works correctly and the task completed without any syntax errors.



# Section F – Bonus

## F1 – Rank Students by GPA Within Enrollment Cohorts

### Testing Process

I used the `DENSE_RANK()` window function with:

```sql
DENSE_RANK() OVER (
    PARTITION BY enrollment_date
    ORDER BY gpa DESC
)
```

The `PARTITION BY` divides the students into separate groups based on their enrollment date.

The `ORDER BY gpa DESC` ranks them from the highest GPA to the lowest GPA within each group.

I also used the `||` operator to display the full name.

### What I Observed

I executed the query in SQL Developer.

- The query returned **50 rows**.
- The `GPA_RANK` column showed the ranking correctly.
- For the cohort date `01-SEP-24`, the ranking restarted within that group.
- **Mia Martin** had the highest GPA in that group with **3.8**.
- **Willow Sanchez**, **Yara Allen**, and **Kara Carter** all had a GPA of **3.7** and received the same rank of **3**.
- The query completed without any syntax errors.



# Important Database Observations

During testing, I noticed some issues with the sample data in my database. These affected some of the results even though the SQL query logic was working as expected.

## 1. NULL Scores

For **B4**, the query returned 0 rows because all scores in the `enrollments` table were `NULL`.

I confirmed this using:

```sql
SELECT COUNT(*)
FROM enrollments
WHERE score IS NOT NULL;
```

The result was `0`.

## 2. Mismatched Student and Enrollment IDs

For **C1**, **C4**, and **D1**, some IDs in the `enrollments` table did not match the IDs in the `students` table.

This affected the results of the joins and subqueries.

## 3. Verification Before DELETE

For **E3**, I used a `SELECT` statement before running the `DELETE` statement.

This allowed me to confirm that the correct 5 records would be deleted before making the change.




# Tools Used

- **Oracle Database**
- **Oracle SQL Developer**
- **SQL**



# Conclusion

This assignment helped me practice different SQL concepts using an Oracle database.

I worked with basic queries, filtering, aggregate functions, joins, subqueries, data modification, views, and a window function.

I also tested each query in SQL Developer and checked the results to make sure the queries were working according to the requirements.

For some queries, the results were affected by the data available in the database, such as `NULL` scores and mismatched IDs. I documented these results instead of changing the data just to produce a different output.

Overall, the assignment gave me practical experience in writing and testing SQL queries and understanding how different SQL statements work with relational database tables.
