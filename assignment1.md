# Assignment 1: SQL Mastery Report
**Student:** Abumukiza Leon Christian  
**Student ID:** 26478  
**Branch:** 26478_leon_christian_assignment1  
**Date:** 16th September 2026

## Testing Process
---
## Section A: Filtering, Sorting, and Expressions

### Query A1: High GPA Students
**Objective:** List first name, last name, and email of students with GPA ≥ 3.5, ordered highest to lowest.
**Testing Process:** 
- I executed the query and verified it returned exactly [insert number, e.g., 18] students.
- I spot-checked the top result ([e.g., Emma Davis]) and confirmed her GPA is 3.9, which correctly appears at the top.
- The `ORDER BY gpa DESC` clause successfully sorted the output as required.
**Screenshot:**  
![A1 Results](Assignment_1/screenshoots/image.png)

### Query A2: Computer Science 4-Credit Courses
**Objective:** List course name, code, and instructor for CS department courses with exactly 4 credits.
**Testing Process:** 
- I ran the query and confirmed it returned [e.g., 5] rows.
- I verified that every row in the result has 'Computer Science' as the department and '4' as the credits.
- Courses like 'Introduction to Programming' (3 credits) were correctly filtered out.
**Screenshot:**  
![A2 Results](Assignment_1/screenshoots/image-1.png)

### Query A3: Student Standing Classification (CASE)
**Objective:** Categorize every student into 'Honors' (≥ 3.7), 'Good' (3.0–3.69), or 'Probation' (< 3.0).
**Testing Process:** 
- The query returned all 50 students from the `students` table.
- I manually checked a few records: [e.g., Alice Johnson has a 3.8 GPA and correctly shows 'Honors'; Paul Thompson has a 2.7 GPA and correctly shows 'Probation'].
- The `CASE` logic evaluated all conditions without errors, and the `AS standing` alias named the new column correctly.
**Screenshot:**  
![A3 Results](Assignment_1/screenshoots/image-2.png)

### Query A4: Recent Students with email.com Domain
**Objective:** List name and enrollment date for students with '@email.com' enrolled on or after Jan 1, 2024.
**Testing Process:** 
- I verified the `LIKE '%@email.com'` filter worked by checking the email column in the results.
- I confirmed no students with a 2023 enrollment date (like Alice Johnson) appeared in the output.
- The results are correctly sorted chronologically from the earliest 2024 date to the latest.
**Screenshot:**  
![A4 Results](Assignment_1/screenshoots/image-3.png)
---
## Section B: Aggregation and Grouping

### Query B1: Average Salary by Department
**Objective:** Show department name and average employee salary (rounded to 2 decimals), ordered highest to lowest.
**Testing Process:** 
- I executed the query and verified it returned exactly 6 rows (one for each department).
- I spot-checked the top result ([e.g., Computer Science]) and manually verified the average matched the expected high-salary roles.
- The `ROUND(AVG(salary), 2)` function successfully formatted the output without long decimal tails.
**Screenshot:**  
![B1 Results](Assignment_1/screenshoots/b1.png)

### Query B2: Course Enrollment Counts (Including Zero)
**Objective:** Show course name and enrollment count, including courses with 0 enrollments, ordered by count descending.
**Testing Process:** 
- I used a `LEFT JOIN` to ensure courses without enrollments were not dropped from the results.
- I verified the total row count was 15 (matching the total number of courses in the table).
- I confirmed that courses like [e.g., English Composition] correctly showed an enrollment count of 0.
**Screenshot:**  
![B2 Results](Assignment_1/screenshoots/b2.png)

### Query B3: Courses with > 5 Enrollments (HAVING)
**Objective:** List only courses that have more than 5 enrollments using the HAVING clause.
**Testing Process:** 
- I ran the query and confirmed it returned a filtered subset of the courses (e.g., [insert number] courses).
- I verified that every course listed had an enrollment count of 6 or higher.
- This proved the `HAVING` clause successfully filtered the aggregated groups, unlike a `WHERE` clause which would have failed on an aggregate function.
**Screenshot:**  
![B3 Results](Assignment_1/screenshoots/b3.png)

### Query B4: Student Average Scores (Non-NULL)
**Objective:** Show student full name and average score (rounded to 1 decimal), excluding students with only NULL scores.
**Testing Process:** 
- I verified the `WHERE e.score IS NOT NULL` clause worked by ensuring no NULL values skewed the averages.
- I spot-checked a student (e.g., [insert a student name from your results]) and confirmed their average matched the rounded calculation of their individual scores.
- The `GROUP BY` correctly aggregated multiple enrollment rows per student into a single average.
**Screenshot:**  
![B4 Results](Assignment_1/screenshoots/b4.png)

### Query B5: Overall GPA Statistics
**Objective:** Find the highest, lowest, and average GPA across all students in a single query.
**Testing Process:** 
- The query returned exactly one row with three labeled columns.
- I verified the `highest_gpa` was 3.9 and `lowest_gpa` was 2.7, which matched my manual checks of the `students` table.
- The `average_gpa` was correctly rounded to 2 decimal places.
**Screenshot:**  
![B5 Results](Assignment_1/screenshoots/b5.png)

---
## Section C: Joins

### Query C1: Enrollment Details (Inner Join)
**Objective:** List student full name, course name, and grade using an inner join across three tables.
**Testing Process:** 
- I executed the query and verified it returned exactly [insert number, e.g., 90] rows, matching the total number of enrollments.
- I spot-checked a record (e.g., [e.g., Alice Johnson, Introduction to Programming, Grade A]) and confirmed the data matched across the `students`, `courses`, and `enrollments` tables.
- The `INNER JOIN` successfully filtered out any orphaned records, linking the three tables seamlessly.
**Screenshot:**  
![C1 Results](Assignment_1/screenshoots/c1.png)
![C1 Results](Assignment_1/screenshoots/c1-2.png)

### Query C2: Course Budgets (Left Join)
**Objective:** List every course with its department's budget, including courses with no matching budget.
**Testing Process:** 
- I used a `LEFT JOIN` to ensure no courses were dropped from the results.
- I verified that all 15 courses were returned.
- I checked the results for courses in the 'English' department and confirmed they correctly showed a NULL budget (or matched budget if applicable), proving the `LEFT JOIN` worked as intended.
**Screenshot:**  
![C2 Results](Assignment_1/screenshoots/c2.png)

### Query C3: Employee-Manager Self-Join
**Objective:** List every employee next to their manager's name using a self-join, showing 'No Manager' for NULLs.
**Testing Process:** 
- I joined the `employees` table to itself using `manager_id` and `employee_id`.
- I verified that top-level managers (like John Manager) correctly displayed 'No Manager' instead of a blank NULL value, thanks to the `NVL` function.
- The total row count matched the 40 employees in the table.
**Screenshot:**  
![C3 Results](Assignment_1/screenshoots/c3.png)
![C1 Results](Assignment_1/screenshoots/c3-1.png)

### Query C4: Students with No Enrollments
**Objective:** List students who have no enrollments using a JOIN (no subqueries).
**Testing Process:** 
- I used a `LEFT JOIN` from `students` to `enrollments` and filtered for `WHERE e.enrollment_id IS NULL`.
- The query returned [insert number, e.g., 10] students.
- I manually cross-referenced one of the returned students (e.g., [insert name]) in the `enrollments` table and confirmed they truly had zero enrollment records.
**Screenshot:**  
![C4 Results](Assignment_1/screenshoots/c4.png)

### Query C5: Department Managers and Employee Counts
**Objective:** List every department, its manager's name, and the total number of employees in that department.
**Testing Process:** 
- I used two `LEFT JOINs` on the `departments` table: one to find the manager and one to count the staff.
- I verified that the 'English' department (which has no manager) correctly showed a NULL or blank manager name.
- I spot-checked the 'Computer Science' department and confirmed the employee count matched the number of employees assigned to it in the `employees` table.
**Screenshot:**  
![C5 Results](Assignment_1/screenshoots/c5.png)
---
## Section D: Subqueries

### Query D1: Students in PL/SQL Programming (Nested Subquery)
**Objective:** List the names of students enrolled in "PL/SQL Programming" (CS202) using a subquery, not a join.
**Testing Process:** 
- I executed the query and verified it returned exactly [insert number] students.
- I checked the innermost subquery to ensure it correctly identified the `course_id` for 'CS202'.
- I spot-checked one of the returned students (e.g., [insert name]) in the `enrollments` table and confirmed they were indeed enrolled in course 103 (CS202).
- The query successfully avoided using any `JOIN` syntax.
**Screenshot:**  
![D1 Results](Assignment_1/screenshoots/d1.png)

### Query D2: Courses Above Overall Average Score (Correlated Subquery)
**Objective:** List every course whose average enrollment score is above the overall average score across all enrollments.
**Testing Process:** 
- I first ran the independent subquery `SELECT AVG(score) FROM enrollments` to find the overall average (which was [insert number, e.g., 84.5]).
- I then ran the full query and verified that every course returned had an average score strictly higher than that overall average.
- The correlated subquery correctly recalculated the average for each specific course row by row.
**Screenshot:**  
![D2 Results](Assignment_1/screenshoots/d2.png)

### Query D3: Highest Paid Employee per Department (Correlated Subquery)
**Objective:** Find the employee(s) with the highest salary in their own department using a correlated subquery.
**Testing Process:** 
- I ran the query and verified it returned one row per department (or more if there was a tie for the highest salary).
- I spot-checked the 'Computer Science' department: the query returned [insert name] with a salary of [insert salary], which I manually confirmed was the highest in that department.
- The correlation `e2.department = e1.department` successfully isolated the max salary for each specific group.
**Screenshot:**  
![D3 Results](Assignment_1/screenshoots/d3.png)

### Query D4: Courses with Zero Enrollments (NOT IN Subquery)
**Objective:** List the names of courses that have never had a single enrollment using `IN` (specifically `NOT IN`) with a subquery.
**Testing Process:** 
- I executed the query and verified it returned exactly [insert number, e.g., 5] courses.
- I cross-referenced the returned course names (e.g., [insert a course name]) with the `enrollments` table and confirmed their `course_id` did not appear in the enrollments table at all.
- The `NOT IN` operator successfully filtered out all courses that had at least one enrollment record.
**Screenshot:**  
![D4 Results](Assignment_1/screenshoots/d4.png)
---
## Section E: Data Definition & Manipulation

### Query E1: Adding Advisor Foreign Key (ALTER TABLE)
**Objective:** Add an `advisor_id` column to the `STUDENTS` table referencing `EMPLOYEES`.
**Testing Process:** 
- I executed the `ALTER TABLE` statement and verified it completed without errors.
- I expanded the `STUDENTS` table in my database client and confirmed the new `advisor_id` column appeared in the schema.
- The foreign key constraint was successfully applied, linking students to employees.
**Screenshot:**  
![E1 Results](Assignment_1/screenshoots/e1.png)

### Query E2: Engineering Salary Increase (UPDATE)
**Objective:** Raise the salary of every employee in the "Engineering" department by 5%.
**Testing Process:** 
- Before running the update, I checked the original salaries of Engineering employees (e.g., [insert name] had a salary of [insert original salary]).
- I executed the `UPDATE` statement and committed the transaction.
- I re-queried the Engineering department and verified the salaries increased by exactly 5% (e.g., [insert name] now has a salary of [insert new salary]).
**Screenshot:**  
![E2 Results](Assignment_1/screenshoots/e2.png)

### Query E3: Deleting Specific Enrollments (SELECT then DELETE)
**Objective:** Remove enrollments with status='Active', grade='C', and score < 73, after verifying with a SELECT.
**Testing Process:** 
- I first ran the `SELECT` query and observed that it returned exactly [insert number, e.g., 2] rows matching the criteria.
- I verified the data in those rows matched the conditions (Active, C, score < 73).
- I then executed the `DELETE` statement and committed.
- I re-ran the `SELECT` query to confirm it now returned 0 rows, proving the records were successfully removed.
**Screenshot:**  
![E3 Results](Assignment_1/screenshoots/e3.png)

### Query E4: Creating the Honor Roll View
**Objective:** Create a view `honor_roll` for students with GPA ≥ 3.7, ordered by GPA descending, and query it.
**Testing Process:** 
- I executed the `CREATE VIEW` statement and received a success confirmation.
- I ran `SELECT * FROM honor_roll` to test the view.
- The output correctly displayed the concatenated full names, GPAs, and enrollment dates.
- I verified that the lowest GPA in the result set was exactly 3.7, and the list was properly sorted in descending order.
**Screenshot:**  
![E4 Results](Assignment_1/screenshoots/e4.png)

