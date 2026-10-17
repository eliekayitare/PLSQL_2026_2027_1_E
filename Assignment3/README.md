# Assignment 3: Cursors and Advanced Data Processing

1. Introduction

This assignment is about using SQL and PL/SQL to work with data in an Oracle database. The main goal is to learn how to retrieve many rows, process them one by one, calculate results and display information.

The assignment uses the STUDENTS, COURSES, ENROLLMENTS, EMPLOYEES and DEPARTMENTS tables.

2. How to Prepare the Assignment

1. Connect to the Oracle database using the correct database account.
2. Open the SQL file where the assignment code is written.
3. Run `SET SERVEROUTPUT ON` to allow PL/SQL messages to appear.
4. Read each question carefully and identify the table, information and cursor technique required.
5. Write the code for each task and add comments explaining what it does.
6. Run each task and check the output.
7. Correct any errors and test the task again.
8. Save the code, screenshots and explanations for the final report.
9. Keep the files inside the `Assignment3` folder.
10. Commit the work and push it to the required assignment branch in the class repository. Do not push to `main`.


Section A: Revision of Previous Chapters

 A1. Student Performance Query

**Goal:** Find students whose average score is at least 85 and show their performance.

**Steps followed:**

1. Start with the ENROLLMENTS table because it contains the students' scores.
2. Join it with the STUDENTS table to get each student's full name.
3. Ignore enrollments where the score is NULL because they have not been graded.
4. Group the records by student to calculate the number of graded courses, average score and highest score.
5. Use `HAVING` to keep only students whose average score is 85 or above.
6. Use `RANK()` to rank students according to their average scores.
7. Order the results by rank.

**Logic:** Grouping collects each student's graded results together. Aggregate functions calculate the statistics, while `RANK()` shows how students compare with one another.

**Testing:** Run the query and record the actual number of students returned.

 A2. Course Demand

**Goal:** Display the credits, number of enrolled students and fill rate for courses 101 to 115.

**Steps followed:**

1. Declare variables using `%TYPE` so they match the data types of the database columns.
2. Create a numeric `FOR` loop from course ID 101 to 115.
3. For each course, use `SELECT INTO` to retrieve its course code, credits and maximum number of students.
4. Count the students enrolled in that course.
5. Calculate the fill rate using:

   Fill rate = (Number enrolled / Maximum students) × 100

6. Use `CASE` to label the course as Low Demand, Moderate Demand or High Demand.
7. Use `IF` statements to count how many courses belong to each category.
8. Print the course information and the final totals.

**Logic:** The loop repeats the same process for every course. This approach uses one query for each course. A cursor could process multiple course records more efficiently because it can retrieve them together.

Section B: Implicit Cursors

Implicit cursors are managed automatically by Oracle when SQL statements such as UPDATE and DELETE are executed. Their attributes help us understand what happened.

B1. Update Enrollment Status

**Goal:** Mark graded enrollments in Mathematics courses as Completed.

**Steps followed:**

1. Write an UPDATE statement for the ENROLLMENTS table.
2. Use a subquery on COURSES to identify courses belonging to the Mathematics department instead of typing course IDs manually.
3. Update only enrollments whose scores are not NULL.
4. Immediately check `SQL%FOUND` to see whether any rows were affected.
5. Use `SQL%ROWCOUNT` to display the number of updated enrollments.
6. Run `ROLLBACK` to undo the changes and print a message confirming the rollback.

**Logic:** `SQL%FOUND` tells us whether the statement affected at least one row. `SQL%ROWCOUNT` tells us how many rows were affected. `ROLLBACK` prevents the test changes from remaining in the database.

B2. Delete an Enrollment

**Goal:** Check whether an enrollment exists before reporting that it was deleted.

**Steps followed:**

1. Declare variables for the student ID and course ID.
2. Write a DELETE statement that matches both values.
3. Check `SQL%NOTFOUND` immediately after the DELETE.
4. If no row was deleted, print a message saying the enrollment was not found.
5. Otherwise, print a message saying the enrollment was removed.
6. Run the test with student 1050 and course 999.
7. Run it again with student 1050 and course 105.
8. Use `ROLLBACK` after each test.

**Logic:** The DELETE statement looks for a record matching both IDs. `SQL%NOTFOUND` tells us when no matching record was deleted. `SQL%ISOPEN` is always FALSE for these implicit cursors because Oracle manages them automatically and closes them after the statement finishes.

 Section C: Explicit Cursors

An explicit cursor is declared by the programmer and gives more control over how query results are processed.

 C1. Students in the September 2024 Cohort

**Goal:** Display students enrolled on 1 September 2024, ordered by GPA, and calculate their average GPA.

**Steps followed:**

1. Declare a cursor that selects the student ID, full name, email and GPA.
2. Filter the records using `enrollment_date = DATE '2024-09-01'`.
3. Order the results from the highest GPA to the lowest.
4. Declare a record variable using the cursor's `%ROWTYPE`.
5. Open the cursor to begin retrieving records.
6. Use `FETCH` inside a loop to retrieve one student at a time.
7. Stop the loop when `%NOTFOUND` becomes TRUE.
8. Print each student with a number, and add the GPA to a running total.
9. Count the students and calculate the average GPA inside the loop.
10. Close the cursor and print the total number of students and average GPA.

**Logic:** The cursor provides the matching students one by one. A running total and count allow the average to be calculated without using the SQL `AVG()` function.

 C2. Top Five Highest-Paid Employees

**Goal:** Display the five employees with the highest salaries and practise cursor attributes.

**Steps followed:**

1. Declare a cursor that selects employees and orders them by salary from highest to lowest.
2. Before opening it, check `%ISOPEN` and display the cursor state.
3. Open the cursor and check `%ISOPEN` again.
4. Fetch employees one at a time.
5. Use `%ROWCOUNT` to number the employees and stop after five rows.
6. Print the value of `%ROWCOUNT` after the loop.
7. Close the cursor and check `%ISOPEN` for the final time.

**Logic:** `%ISOPEN` shows whether the explicit cursor is open. `%ROWCOUNT` counts the rows fetched so far, not all the employees in the table. Since the loop stops after five employees, the final count is five when five rows are available.

 Section D: Cursor FOR Loops and Parameterised Cursors

A cursor FOR loop automatically opens the cursor, fetches its rows and closes it when finished.

 D1. Course Rosters

**Goal:** Display the students enrolled in courses 101, 103 and 110, together with their scores and grades.

**Steps followed:**

1. Declare a cursor with a parameter called `p_course_id`.
2. Make the cursor return the students, scores and grades for the selected course.
3. Order students by score, with ungraded students last.
4. Use a loop to process course IDs 101, 103 and 110.
5. Print the course heading.
6. Use a cursor FOR loop to display each enrolled student.
7. Display "Not graded" when a student's score is NULL.
8. Count the total students and the number with grades.
9. Calculate the average of the graded scores only.
10. If a course has no enrolled students, print "No students enrolled".

**Logic:** The cursor parameter lets the same query work for different courses. The cursor FOR loop handles opening, fetching and closing automatically.

 D2. Employees Earning Above Their Department Average

**Goal:** Find employees whose salaries are greater than their own department's average salary.

**Steps followed:**

1. Create an outer cursor FOR loop over the DEPARTMENTS table.
2. For each department, calculate its average salary.
3. Pass the department ID and average salary to a second cursor.
4. Use the second cursor to find employees earning more than that average.
5. Print each employee's name, salary and amount above the average.
6. Count all employees displayed across the departments.
7. If a department has no staff, print "No staff in this department".

**Logic:** Each department has its own average salary. Comparing employees against that department's average gives a fair comparison within each department rather than comparing everyone against one overall average.

# Section E: Cursor Variables

 E1. One Cursor, Three Reports

**Goal:** Use one cursor variable to produce three different student reports.

**Steps followed:**

1. Declare a variable of type `SYS_REFCURSOR`.
2. Declare `v_report` to store the report type.
3. Use `IF/ELSIF` or `CASE` to choose the correct query.
4. For HONOURS, select students with GPA 3.7 or above.
5. For PROBATION, select students with GPA below 3.0.
6. For NEW_INTAKE, select students enrolled on or after 1 September 2024.
7. If the report type is unknown, print "Unknown report type" without opening the cursor.
8. Use one common loop to fetch and print the selected report's rows.
9. Display the number of rows returned and close the cursor.
10. Test all four cases: HONOURS, PROBATION, NEW_INTAKE and an unknown value.

**Logic:** A cursor variable can point to different query results. Although each report uses a different query, the queries return the same columns, allowing one loop to process them all.

 Section F: FOR UPDATE and WHERE CURRENT OF

F1. Score Curve for Introduction to Programming

**Goal:** Add three points to graded scores below 80 in course 101, without allowing scores above 100, and recalculate the letter grades.

**Steps followed:**

1. Declare a cursor for graded enrollments in course 101 where the score is below 80.
2. Use `FOR UPDATE OF score, grade` so the selected rows can be updated safely.
3. Process the rows using a cursor FOR loop.
4. Calculate the new score by adding three points, with a maximum of 100.
5. Recalculate the letter grade using the scale in Assignment 2.
6. Update the current row using `WHERE CURRENT OF`.
7. Print the old and new scores and grades.
8. Count the number of enrollments updated.
9. Print the total and run `ROLLBACK`.

**Logic:** `FOR UPDATE` locks the selected rows so another transaction cannot change them while the update is being performed. `WHERE CURRENT OF` updates the row currently being processed by the cursor. The locks are released when the transaction is committed or rolled back.

Section G: Combined Challenge

 G1. Computer Science Course Performance Report

**Goal:** Create a report for every course offered by the Computer Science department.

**Steps followed:**

1. Declare an explicit outer cursor for Computer Science courses.
2. Order the courses by course code.
3. Open the outer cursor and fetch each course.
4. For every course, use an inner parameterised cursor FOR loop to retrieve its enrollments.
5. Count the enrolled students and the graded scores.
6. Calculate the minimum, maximum and average graded score inside the loops.
7. Use `CASE` to label the course:
   - Strong: average score of 85 or above.
   - Satisfactory: average score from 75 to below 85.
   - Needs Attention: average score below 75.
   - No results yet: no graded scores.
8. Display the course code, course name, instructor, enrollment count, maximum capacity, score statistics and label.
9. Identify students whose scores are below the course average.
10. After processing the enrollments, print the course's below-average student names.
11. Close the outer cursor when all courses have been processed.
12. Print the total number of courses processed, the course with the highest average score and the total number of below-average students found.

**Logic:** This task combines explicit cursors, parameterised cursors, loops, conditions and calculations. The outer cursor processes the courses, while the inner cursor processes the enrollments for each course. The required figures are calculated during processing rather than through a separate aggregate query.

 4. Testing the Assignment

Each task should be tested separately before moving to the next one.

1. Run `SET SERVEROUTPUT ON`.
2. Execute the SQL or PL/SQL block.
3. Read the output and compare it with the task requirements.
4. Check that the correct cursor technique was used.
5. Check special cases, such as no matching records, NULL scores or an unknown report type.
6. Confirm that every explicitly opened cursor is closed, including when an error occurs.
7. Confirm that the data-changing tasks end with `ROLLBACK`.
8. Save screenshots of the actual results for the PDF report.

The actual outputs and the number of rows returned should be recorded after running the code. They should not be guessed.

 5. Challenges and Lessons Learned

The main challenge in this assignment is understanding when to use each cursor technique. An implicit cursor is managed by Oracle, while an explicit cursor gives the programmer control over fetching rows. Cursor FOR loops make processing easier because Oracle manages the cursor automatically.

I also learned how to use cursor attributes to check the results of SQL statements, how to process data with loops and conditions, and how to calculate totals and averages while processing rows.

**My own challenges:** Before submitting, I should add the specific errors I actually encountered, explain what caused them and describe how I corrected them.

 6. What I Would Do With More Time

If I had more time, I would test each task with additional cases, especially when no records are found or when some scores are NULL. I would review all calculations and compare the output carefully with the assignment requirements. I would also improve the comments, make sure every screenshot is clear, and check the SQL file, README and PDF before pushing the final version to the required branch.


