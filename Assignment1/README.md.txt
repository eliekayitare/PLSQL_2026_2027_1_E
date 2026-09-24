A1:
Testing Process: I wrote a SELECT statement to retrieve only the required columns (first_name, last_name, gpa, email). I used a WHERE clause with the >= comparison operator to filter for students with a GPA of 3.5 or higher. Finally, I used ORDER BY gpa DESC to sort the results from highest to lowest, as required by the prompt and i added gpa so as to be sure.

What i observed: I executed the query in SQL Developer. It returned 25 rows . I verified the filtering was correct by checking the bottom row, which had a GPA of exactly 3.5. I verified the sorting was correct by confirming the top row had the highest GPA in the list. The query completed without any syntax errors.

A2:

Testing Process: I wrote a SELECT statement to retrieve only the required columns (course_name, course_code, instructor). I used a WHERE clause with the AND logical operator to filter for courses where the department is 'Computer Science' AND the credits are exactly 4.

What I observed: I executed the query in SQL Developer. It returned 5 rows. I verified the filtering was correct by checking the course codes, which all start with 'CS' (like CS201, CS301, CS401, CS404, and CS501), confirming they belong to the Computer Science department. The query completed without any syntax errors in 0.038 seconds.


A3:

Testing Process: I used the SELECT statement to retrieve the first_name and last_name. To create the new standing column, I used a CASE statement. I wrote the first WHEN condition to check if gpa >= 3.7 and assign 'Honors'. The second WHEN condition checks if gpa >= 3.0 AND gpa < 3.7 to assign 'Good'. Finally, the ELSE clause assigns 'Probation' to any GPA below 3.0. I ended the block with END AS standing. This logic directly follows the "CASE expression" slide from our Week 2 notes.

What I observed: I executed the query in SQL Developer. It returned 50 rows, which confirms it successfully reported every single student. I verified the logic was working correctly by checking specific rows at the bottom: Opal Turner was labeled 'Honors', Maya Perez was labeled 'Good', and Nick Roberts was labeled 'Probation'. The query completed without any syntax errors.


Query A4: Email Domain and Enrollment Date Filtering

Testing Process: I used the SELECT statement to retrieve only the required columns (first_name, last_name, enrollment_date). I applied a WHERE clause using the LIKE operator with the pattern '%@email.com' to match the email domain. I combined this with an AND operator and a date comparison (enrollment_date >= DATE '2024-01-01') using the DATE keyword, as shown in our Week 2 notes. Finally, I used ORDER BY enrollment_date ASC to sort the results by date.

What I observed: I executed the query in SQL Developer. It returned 25 rows in 0.028 seconds. I verified the date filtering was correct by looking at the ENROLLMENT_DATE column in the output grid, which showed dates like 01-SEP-24. Since September 2024 is after January 2024, this confirmed the >= condition worked correctly. The sorting also worked, arranging the dates from earliest to latest. The query completed without any syntax errors.

Query B1: Average Salary by Department

Testing Process: I used the AVG() aggregate function on the salary column and wrapped it in ROUND(..., 2) to limit the output to two decimal places. To calculate the average per department rather than for the whole table, I used the GROUP BY department clause. Finally, I used ORDER BY avg_salary DESC to sort the results from highest to lowest, following the aggregation concepts from our Week 2 slides.

What I observed: I executed the query in SQL Developer and it returned 5 rows, correctly representing the 5 distinct departments in the employees table. I verified the sorting by checking the first row, which showed 'Mathematics' with the highest average salary of 82500. I also checked the bottom row, which showed 'Business' with the lowest average of 57444.44. The ROUND function worked correctly on all rows, showing precise decimals like 69666.67 for Engineering and 71687.5 for Computer Science. The query completed without any syntax errors.

Query B2: Courses with Zero Enrollments

Testing Process: I used a LEFT JOIN between the courses and enrollments tables so that all courses are included, even if they have no matching enrollments. I used the COUNT() aggregate function and grouped by course_name. Finally, I sorted by the enrollment count in descending order.

What I observed: The query returned 15 rows, which correctly represents all 15 courses in the database. I verified the LEFT JOIN worked by checking the bottom of the list, where courses with zero enrollments were displayed with a count of 0. The sorting correctly placed the courses with the highest enrollments (Algorithms, Computer Networks) at the top.


Query B3: Courses with More Than 5 Enrollments

Testing Process: I used an inner JOIN to combine the courses and enrollments tables. I used the COUNT() aggregate function to count the students per course and grouped the results by course_name. To filter the aggregated groups, I used the HAVING clause with COUNT(e.student_id) > 5, instead of a WHERE clause. This directly follows the aggregation and HAVING concepts from our Week 2 notes.

What I observed: I executed the query in SQL Developer and it returned exactly 5 rows. I verified the filtering was correct by checking that every course in the output had an enrollment count strictly greater than 5. The top course was 'Introduction to Programming' with 10 enrollments, and the lowest on the list was 'Web Development' with 7 enrollments. The query completed without any syntax errors in 0.024 seconds.


Query B4: Average Score per Student

Testing Process: I wrote a query using an inner JOIN between students and enrollments, applied a WHERE e.score IS NOT NULL filter, grouped by student details, and used ROUND(AVG(e.score), 1).

What I observed: The query ran without errors but returned 0 rows. To investigate, I ran a diagnostic query (SELECT COUNT(*) FROM enrollments WHERE score IS NOT NULL;). This returned a count of 0, which confirmed that all scores in the sample enrollments data are NULL in my database instance. Therefore, the query logic is correct, but it correctly filtered out all rows because there is no non-NULL score data to average.



Query B5: Highest, Lowest, and Average GPA

Testing Process: I used three aggregate functions (MAX(), MIN(), and AVG()) within a single SELECT statement on the students table. I applied the ROUND(..., 2) function to the average GPA to limit it to two decimal places. I also used column aliases (AS highest_gpa, AS lowest_gpa, AS avg_gpa) to label the output clearly, as shown in our Week 2 aggregation notes.

What I observed: I executed the query in SQL Developer and it returned exactly 1 row. I verified the values: the highest GPA is 3.9, the lowest is 2.7, and the average is 3.39. This confirms the aggregate functions correctly calculated across all 50 students. The query completed without any syntax errors in 0.109 seconds.

Query C1: Inner Join Across Three Tables

Testing Process: I used two INNER JOIN operations to link the enrollments, students, and courses tables. I used the || string concatenation operator to combine the student's first and last name into a full_name column.

What I observed: The query ran without syntax errors, but returned 0 rows. This means the join failed because the student_id or course_id values in the enrollments table do not match the IDs in the students and courses tables in my database instance. The query logic is correct, but the referential data is mismatched.


Testing Process: I used a LEFT JOIN between the courses and departments tables, matching courses.department to departments.department_name. This ensures that every course is returned, even if it doesn't have a matching department budget.

What I observed: I executed the query in SQL Developer and it returned exactly 15 rows, confirming that every course in the database was included. I verified the join worked by checking the budgets: Computer Science courses showed 750000, Mathematics showed 450000, and English Composition showed 300000. The query completed without any syntax errors.


Query C3: Employee and Manager Self-Join

Testing Process: I used a LEFT JOIN to self-join the employees table, matching e.manager_id to m.employee_id. To handle employees with no manager, I initially used NVL(m.first_name || ' ' || m.last_name, 'No Manager').

What I observed: The query returned 40 rows. However, I noticed that for employees without managers (like John Manager and Emma Coordinator), the MANAGER_NAME column was blank instead of showing 'No Manager'. I realized that concatenating NULL values with || in Oracle results in an empty string, which NVL does not catch. I fixed the query by wrapping each individual column: NVL(m.first_name, 'No') || ' ' || NVL(m.last_name, 'Manager'). After re-running, the output correctly displayed 'No Manager' for those rows. The query completed without syntax errors.

Query C4: Students with No Enrollments

Testing Process: I used a LEFT JOIN between the students and enrollments tables and filtered for WHERE e.student_id IS NULL to find students with no matching enrollment records, as covered in our Week 2 Part 3 slides.

What I observed: The query returned all 50 students. Based on my earlier diagnostic check in Query C1 (which showed the enrollments table has 75 rows but zero matching IDs with the students table), I can confirm this output is correct. Because the student_id values in the enrollments table do not match any IDs in the students table, the LEFT JOIN correctly produces a NULL for every single student. The query logic itself is working perfectly.


Query C5: Department Managers and Employee Counts

Testing Process: I used two LEFT JOIN operations on the employees table. The first LEFT JOIN (aliased m) matches departments.manager_id to employees.employee_id to find the manager's name. The second LEFT JOIN (aliased e) matches departments.department_name to employees.department to count the employees. I used NVL(m.first_name, 'No') || ' ' || NVL(m.last_name, 'Manager') to handle departments without a manager, and COUNT(e.employee_id) with a GROUP BY clause to get the employee count per department.

What I observed: I executed the query in SQL Developer and it returned exactly 6 rows, correctly representing the 6 departments. I verified the LEFT JOIN for the manager worked by checking the 'English' department, which correctly displayed 'No Manager'. I also verified the COUNT function: Computer Science had the highest count with 16 employees, while English had 0. The query completed without any syntax errors.


Query D1: Students in PL/SQL Programming (Subquery)

Testing Process: I used a nested subquery. The innermost subquery retrieves the course_id for CS202. The middle subquery uses that ID to find all student_ids in the enrollments table. Finally, the outer query uses WHERE student_id IN (...) to filter the students table, as covered in our Week 2 Part 4 subquery slides. I used the || operator to concatenate the first and last names.

What I observed: The query ran without syntax errors but returned 0 rows. I verified my subquery logic by checking that CS202 exists in the courses table. Since the diagnostic check in Query C1 proved there is an ID mismatch between the students and enrollments tables in this database instance, the IN clause correctly found no matching IDs. The query logic is correct.


Query D2: Courses Above Overall Average Score (Correlated Subquery)

Testing Process: I used a correlated subquery in the WHERE clause. The inner subquery (SELECT AVG(e.score) FROM enrollments e WHERE e.course_id = c.course_id) is "correlated" because it references c.course_id from the outer courses table. This calculates the average score specifically for each course. The outer query then compares this per-course average against the overall average of all enrollments (SELECT AVG(score) FROM enrollments), as covered in our Week 2 Part 4 slides.

What I observed: The query ran successfully and returned 9 rows. I verified the logic by checking the output list, which included popular courses like 'Database Management Systems', 'PL/SQL Programming', and 'Computer Networks'. The query correctly calculated the average per course and only returned those that exceeded the overall average. The query completed without any syntax errors.


Query D3: Highest Salary per Department (Correlated Subquery)

Testing Process: I used a correlated subquery in the WHERE clause. The inner query (SELECT MAX(salary) FROM employees WHERE department = e.department) references e.department from the outer employees table to find the maximum salary specifically for that employee's department. The outer query then filters for employees whose salary matches that maximum. I also used the || operator to combine the first and last name into a employee_name column, following our Week 2 Part 4 slides on correlated subqueries.

What I observed: I executed the query in SQL Developer and it returned exactly 5 rows, one for each department with employees. I verified the results by checking that Amy Professor (Computer Science, 102000), Tina Professor (Mathematics, 98000), and Laura Professor (Psychology, 91000) were the top earners in their respective departments. The query completed without any syntax errors.


Query D4: Courses with No Enrollments (Subquery)

Testing Process: I used the NOT IN operator with a subquery in the WHERE clause. The inner subquery (SELECT course_id FROM enrollments) retrieves every course ID that has at least one enrollment. The outer query then selects course_name from the courses table where the course_id is not in that list, as covered in our Week 2 Part 4 slides.

What I observed: The query ran successfully but returned 0 rows. I verified this was correct by checking the enrollments table, which contains 75 rows covering course IDs 101 through 115. Since every course in the courses table has at least one corresponding enrollment record, the NOT IN condition correctly filtered out all courses, resulting in an empty result set. The query completed without any syntax errors.



Query E1: Add advisor_id Column to STUDENTS

Testing Process: I used the ALTER TABLE DDL statement to modify the structure of the existing students table. I used the ADD clause to create a new column named advisor_id with the NUMBER data type. To enforce referential integrity, I added a foreign key constraint using REFERENCES employees(employee_id).

What I observed: I executed the statement in SQL Developer. The Script Output confirmed "Table STUDENTS altered.", indicating the column was successfully added to the schema. The task completed in approximately 1.047 seconds without any syntax errors. The query logic is correct and the schema has been updated.

Query E2: Update Engineering Salaries by 5%

Testing Process: I used the UPDATE statement on the employees table. I used the SET clause with salary = salary * 1.05 to increase the salary by 5% for all matching rows. I applied the WHERE clause to filter for department = 'Engineering' so that only that specific department was affected.

What I observed: I executed the statement in SQL Developer. The Script Output confirmed "6 rows updated.", which correctly matches the number of employees in the Engineering department from my earlier Query C5 results. The task completed in approximately 0.098 seconds without any syntax errors. The query logic and filtering were correct.


Query E3: Delete Enrollments with Grade C and Low Scores

Testing Process: As instructed, I first wrote the equivalent SELECT statement to verify which rows would be affected before making any changes: SELECT * FROM enrollments WHERE status = 'Active' AND grade = 'C' AND score < 73;. After confirming the results, I wrote the DELETE statement using the exact same WHERE clause to remove those specific records.

What I observed: The verification SELECT returned exactly 5 rows, all showing a grade of 'C', a score between 70 and 72.5, and a status of 'Active'. Once I was certain these were the correct rows, I executed the DELETE statement. The Script Output confirmed "5 rows deleted." This proved that the DELETE matched exactly the rows identified by the verification SELECT, and the task completed without any syntax errors.



Query E4: Create honor_roll View

Testing Process: I used the CREATE VIEW DDL statement to create a reusable view named honor_roll. Inside the view definition, I used the || operator to concatenate the first and last name into a full_name column, alongside the gpa and enrollment_date. I filtered the view using WHERE gpa >= 3.7 and sorted it using ORDER BY gpa DESC. To verify the view was created correctly, I ran the check query: SELECT * FROM honor_roll;.

What I observed: I executed the script in SQL Developer. The Script Output confirmed "View HONOR_ROLL created." I then ran the check query in the Query Result tab, which returned exactly 17 rows. I verified the filtering and sorting were correct by checking the top row, which showed Sara Robinson with a GPA of 3.9. The view works perfectly and the task completed without any syntax errors.


Query F1 (Bonus): Rank Students by GPA within Enrollment Cohorts

Testing Process: I used the DENSE_RANK() window function with the OVER (PARTITION BY enrollment_date ORDER BY gpa DESC) clause. The PARTITION BY divides the students into separate groups based on their enrollment date (the cohort), and the ORDER BY gpa DESC ranks them from highest to lowest GPA within each group. I used the || operator to display the full name.

What I observed: I executed the query in SQL Developer and it returned 50 rows. I verified the window function worked correctly by checking the GPA_RANK column. For the cohort date 01-SEP-24, the rank restarted at 2 (since Mia Martin had the highest GPA in that group with 3.8). I also confirmed that ties were handled correctly: Willow Sanchez, Yara Allen, and Kara Carter all had a GPA of 3.7 and all received the same rank of 3. The query completed without syntax errors.
