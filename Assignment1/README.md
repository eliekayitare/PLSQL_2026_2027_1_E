# INSY 8311 - Assignment 1: SQL Mastery
**Student:** Jarwin Monboe (26233)
**Branch:** 26233_jarwin_monboe_assignment1

This report describes my own testing and verification process for each query in `26233_jarwin_monboe_assignment1.sql`, run against the class schema (STUDENTS, COURSES, ENROLLMENTS, EMPLOYEES, DEPARTMENTS).

---

## Section A: Filtering, Sorting, and Expressions

### A1
The query retrieved 25 students, properly ordered in descending order. The first five students are Emma Davis, Opal Turner, Kate Thomas, Sara Robinson, and Chloe Lopez, all having a 3.9 GPA. To check the lower bound, I also reviewed the last five students and found Quinn Garcia, Maya Perez, Carol White, and Amy King, who all had a 3.5 GPA. This verifies that values equal to the specified threshold are included. Notably, email addresses do not have any NULL values, as evidenced by the 25 records retrieved.

### A2
The query retrieved five courses: Database Management Systems, Data Structures, Algorithms, Operating Systems, and Machine Learning, each with an instructor. I double-checked this information by retrieving all Computer Science courses ordered by their credit, which revealed that out of 10 courses, 5 have 3 credits (Introduction to Programming, Web Development, Computer Networks, Software Engineering, and PL/SQL Programming), and 5 have 4 credits (Database Management Systems, Data Structures, Algorithms, Operating Systems, and Machine Learning). This cross-verifies that the query for 4-credit courses was correct.

### A3
I executed the query and found that it retrieved 50 students, which indicates that all GPA ranges were correctly assigned. Using the CASE construct, I evaluated the statements sequentially and found that Grace Wilson, who had a 3.7 GPA, was assigned an 'Honors' grade, which verifies that the condition GPA >= 3.7 is inclusive to 3.7. Similarly, a student with a 3.5 GPA (Carol White) was assigned a 'Good' grade. Using the ELSE clause, David Green with a GPA of 2.9 received a 'Probation' grade. Finally, all 50 students had a non-NULL status since there were no NULL values in the GPA column.

### A4
This is for the students' email domain who enrolled after Jan 1 2024. The query returned 25 out of 50 students. Here I used LIKE and % to find words that begin with email; the email filter did not reduce the result set because all students have that domain email. I checked if the WHERE clause was functioning correctly by looking at the email directly. I also made sure that there were no rows with enrollment dates before 2024-01-01 by looking at the enrollment_date column. Several students (rows 17-25) share the same enrollment date of 01-SEP-24, which I believe accounts for why they do not visibly reorder themselves from one another. The ORDER BY only affects relative ordering when the values are different.

---

## Section B: Aggregation and Grouping

### B1
The query found 5 out of 6 departments. To verify this wasn't a query error, I made a MINUS query of DEPARTMENTS.department_name against DISTINCT employees.department, which found "English" as a department with no employees currently assigned. Since B1 groups by employees.department, a department with zero staff correctly produces no row — there's no average to calculate.

### B2
Did a LEFT JOIN from courses to enrollments and counted e.course_id (not the select all) so any unmatched course would correctly come out as 0 instead of 1. The query found all 15 courses with no row dropping, and I also ran `SELECT COUNT(DISTINCT course_id) FROM enrollments`, which found 15, confirming every course in the schema has at least one enrollment in this database.

So while no row in my output actually shows up as 0, I've confirmed it's because no zero-enrollment course exists, and not because my LEFT JOIN failed to preserve one. The lowest enrollment counts observed were 2 (Machine Learning, Introduction to Psychology).

### B3
Found 5 courses: Introduction to Programming (9), PL/SQL Programming (9), Database Management Systems (8), Web Development (6), Data Structures (6). Cross-validated against my full B2 result set, which had enrollment counts of 9,9,8,6,6,4,4,4,4,3,3,3,3,2,2 across all 15 courses — exactly 5 of those are >5, matching precisely this output. No course in the dataset has exactly 5 enrollments, so I couldn't observe that directly. I also noticed that LEFT JOIN here doesn't change the result compared to an INNER JOIN, while HAVING >5 would naturally exclude any zero-enrollment course regardless of join type, unlike in B2 where LEFT JOIN was necessary.

### B4
Query found 47 of 50 students. I identified the 3 left-out students — Jack Anderson, Nick Roberts, Paul Thompson — using a NOT IN subquery, and confirmed why with a LEFT JOIN against ENROLLMENTS filtered to just those three names. All three came back with NULL enrollment_id and NULL score, meaning they have zero enrollments at all (not just ungraded ones). This confirmed my WHERE e.score IS NOT NULL filter correctly excludes students with no gradable data, and that it's actually due to missing enrollments rather than any issue in the average calculation.

### B5
Returned one row: highest 3.9, lowest 2.7, average 3.39. Verified the highest was correct by looking into A1 (Emma Davis at 3.9 was on top of that sorted list) and verified the lowest independently by doing an `ORDER BY gpa ASC FETCH FIRST 1 ROW ONLY`, which found Paul Thompson at 2.7.

Also noticed that Paul Thompson is one of the 3 students mentioned in B4 who had zero enrollments, so the lowest-GPA student in the database also has no enrollment history — a helpful check that my results across tasks are internally consistent.

---

## Section C: Joins

### C1
I got 70 rows, which is the same number as in the query `SELECT COUNT(*) FROM enrollments`. This shows that no enrollment was dropped due to a missing student or course match. In particular, the three students with zero enrollments (Anderson, Roberts, Thompson) should return nothing when joined with ENROLLMENTS, which is indeed the case.

### C2
Returned all 15 courses as expected. However, I noticed that the value 750000 was repeated several times, and I decided to check if there was an error in the LEFT JOIN. According to my query `SELECT course_name, department FROM courses`, there are indeed 9 "Computer Science" courses in the database, and each of them has a budget of 750000. Presumably, the reason for this is that Computer Science is the most popular specialty at the university, so the course catalog contains many CS-related entries. As a result, the repetition of the budget is fully justified, and the LEFT JOIN operation was performed correctly. I also checked that all courses have valid departments with non-empty budgets, since otherwise there would be fewer than 15 rows in the result set due to the LEFT JOIN preserving unmatched rows. Specifically, the department names are spelled out exactly as the ones in the DEPARTMENTS table (Business, Computer Science, English, Mathematics, Psychology). Thus, all courses have a department that has a corresponding budget, and the LEFT JOIN was performed correctly. This is similar to the situation described in B2, because in that query the preserve-unmatched-rows functionality was also not needed since there were no unmatched rows to preserve.

### C3
My first attempt used `NVL(m.first_name || ' ' || m.last_name, 'No Manager')` in a LEFT JOIN. However, testing this query showed that names of employees without a manager appeared blank. To check this, I selected one such employee (John Manager) and displayed his manager's name in brackets to see the actual value: `[ ]`. Thus, Oracle did not return a NULL value but a space instead. Apparently, the concatenation operator `||` in Oracle replaces a NULL value with an empty string, and therefore the expression `NULL || ' ' || NULL` returns a space `' '` instead of NULL. This is why the NVL query did not work.

To resolve this issue, I used a CASE expression, in which I explicitly specified that if `m.employee_id IS NULL`, then the string 'No Manager' should be displayed. Upon checking this query, I found that all employees who should not have a manager (John Manager, Emma Coordinator, David Professor, Anna Researcher, Julia Technician, Paul Engineer, Amy Professor, Laura Professor, and Tina Professor) now have 'No Manager' as their manager's name. At the same time, employees who do have a manager (for example, Sam Technician → Daniel Technician, Vera Researcher → Kyle Researcher) have their managers' names properly displayed. The total number of rows returned by the query is still 40, which is consistent with the total number of employees in the database.

### C4
I used a LEFT JOIN from students to enrollments and filtered `WHERE e.student_id IS NULL` to find students that have no corresponding row in enrollments. This returned three students: Jack Anderson, Paul Thompson, Nick Roberts — the same basic idea as B4's exclusion test but using a JOIN instead of NOT IN (conceptually an anti-join). Same three students as were found in the NOT IN method of B4, and also the same three as were found by the no-rows JOIN approach of C1. Three different ways of finding these three students makes me pretty confident that this is indeed the right answer.

### C5
Query returned 6 rows (representing the departments), with 2 LEFT JOINs from DEPARTMENTS: first to EMPLOYEES to get the manager name, then to EMPLOYEES again to retrieve the employee count (based on e.department = d.department_name). To verify no duplicated rows (fan-out) happened, I summed the employee_count of all departments (16+9+4+5+6+0 = 40), which equals exactly the total number of rows in the EMPLOYEES table. For the English department, it reports 0 employees, and manager_name is blank/NULL; I confirmed that is correct, since departments.manager_id is actually NULL for the English record (not a foreign key reference to some non-existent employee), and it has indeed 0 employees. Unlike the C3 requirement, which explicitly asked to report 'No Manager' in such a case, here we don't need to replace the blank/NULL value, so I just left it as-is instead of adding a CASE statement.

---

## Section D: Subqueries

### D1
Used a two-level subquery: an inner subquery resolves course_code 'CS202' to its course_id, and a second subquery pulls matching student_ids from ENROLLMENTS, which the outer query matches against STUDENTS. Returned 9 students, matching the enrollment count for PL/SQL Programming found in B3. I confirmed `SELECT COUNT(*) FROM courses WHERE course_code='CS202'` returns exactly 1, justifying the use of `=` rather than `IN` in the inner subquery — Oracle would have thrown a "single-row subquery returns more than one row" error otherwise, so this also serves as a built-in safety check.

### D2
Returned 7 of 15 courses. I verified this precisely by running a side-by-side comparison showing each course's actual average score next to the overall average, confirming all 7 returned courses clearly exceed the overall average, while the next-highest course falls just below it — a near-miss that confirms the correlated subquery is doing an exact numeric comparison rather than some looser threshold.

### D3
Used `e.salary = (SELECT MAX(salary) FROM employees e2 WHERE e2.department = e.department)`, comparing each employee's salary against the max within their own department. Returned 5 rows — one per department with employees. English is absent, consistent with it having zero employees (confirmed earlier in B1 and C5). I cross-checked each result against my B1 average-salary figures: every returned employee's salary exceeds their department's average, which is expected since the max of a group is always ≥ its average. No department returned more than one employee, meaning there were no salary ties for first place in this dataset — though the `=` comparison (rather than a row-limiting clause like ROWNUM=1) would correctly return multiple employees if a tie did exist.

### D4
Returned 0 rows. This is the expected result, not a bug — confirmed earlier in B2 that all 15 courses have at least one enrollment. I also explicitly checked enrollments.course_id for NULLs (`SELECT COUNT(*) FROM enrollments WHERE course_id IS NULL`), which returned 0. This matters because NOT IN silently returns zero rows for every outer row if its subquery contains even one NULL — my query happened to be safe since the data has no NULL course_ids.

---

## Section E: Data Definition & Manipulation

### E1
Ran `ALTER TABLE students ADD advisor_id NUMBER REFERENCES employees(employee_id);`, which succeeded. Verified two ways: DESCRIBE students showed the new ADVISOR_ID NUMBER column with no NOT NULL constraint, and a direct query against user_tab_columns confirmed the same (NUMBER, nullable = Y). I then tested the FK constraint two ways: attempting `UPDATE students SET advisor_id = 999999 ...` (a non-existent employee_id) correctly threw ORA-02291 ("parent key not found"), proving the constraint is enforced, not just declared. I then ran the same UPDATE with a real employee_id (`SELECT MIN(employee_id) FROM employees`), which returned "1 row updated," confirming valid references are accepted correctly.

### E2
Before running the UPDATE, I captured a baseline of all 6 Engineering employees and manually calculated expected post-raise values. Ran `UPDATE employees SET salary = salary * 1.05 WHERE department = 'Engineering';`, which reported "6 rows updated," matching the department's employee count exactly. Re-running the SELECT afterward showed the new values exactly matching every hand-calculated expected value, confirming the 5% raise applied correctly, to the right department, exactly once.

### E3
Before deletion, executed the equivalent SELECT to see affected rows: 5 enrollments found (IDs 8, 20, 26, 50, and 70) with scores 72, 70, 71.5, 72.5, and 71. Performed an additional check by querying scores between 73-75 with the same status/grade filters, which found 5 different rows with scores 75, 74, 73.5, 75, and 74 — confirming that `< 73` was functioning as an exact numeric comparison with no ambiguous overlap between the two sets.

Executed the DELETE (`DELETE FROM enrollments WHERE status = 'Active' AND grade = 'C' AND score < 73;`), which successfully deleted these 5 rows on the first attempt. Confirmed this by executing the same identifying SELECT afterward, which found 0 rows. A subsequent execution of the same DELETE statement correctly reported "0 rows deleted," since those matching rows no longer existed. Ran COMMIT afterward to make the deletion permanent.

After completing this task and confirming the delete/commit behaved correctly, I restored the 5 deleted rows (via INSERT statements with their original values) so my database would remain intact for ongoing coursework outside this assignment. As a result, ENROLLMENTS currently contains all 75 original rows again, even though the DELETE/COMMIT sequence above was genuinely executed and verified as described.

### E4
The view was already created successfully in a previous session. Thus, when I tried to create it again using `CREATE VIEW honor_roll AS ...`, it threw an error because there was already a view by that name in the database, and the CREATE VIEW command in Oracle cannot replace existing objects with the same name. Instead, I had to use `CREATE OR REPLACE VIEW honor_roll AS ...`. Perhaps it would have been better if I had used this command from the beginning, since it is safer and avoids the need to specifically check if a view exists.

Running `SELECT * FROM honor_roll` returned 17 students, sorted correctly by GPA descending (3.9 down to 3.7), confirming the ORDER BY clause inside the view definition persists through a plain SELECT *. The lowest GPA present is exactly 3.7 (e.g., Ella Scott, Grace Wilson), confirming the >= 3.7 boundary is inclusive as intended, not accidentally excluding students at the exact threshold. I cross-checked several names against earlier results: Alice Johnson and Grace Wilson both appeared in A3's 'Honors' classification, and Emma Davis (3.9) matches the highest GPA identified independently in B5 — all consistent.
