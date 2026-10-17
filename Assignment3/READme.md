Assignment 3: Cursors and Advanced Data Processing  

Names:
- ISANO MANYOVU Prince - 29762  
- Pacifique Iradukunda - 29752 

— How to Run

Database Oracle XEPDB1 (lecturer schema)

Prerequisites
 -Oracle Database XE installed with the XEPDB1 pluggable database. 
 -SQL Developer installed. 
 -The assignment schema already created. 
 -Tables STUDENTS, COURSES, ENROLLMENTS, EMPLOYEES, and DEPARTMENTS available.

Steps to Run 
1.Open Oracle SQL Developer. 

2.Connect as the lecturer user using the credentials from the install/config guide (school connection). 

3.Open the Assignment1 folder from the cloned repository.

4.Open the SQL file: 29752_pacifique_iradukunda_assignment1.sql

5.Confirm the school connection is selected before running any query.

6.Run the whole script from Section A to Section G In order.




2.Approach Used

Section A: Recap of Previous Chapters

A1.I joined the STUDENTS and ENROLLMENTS tables using student_id to obtain each student's name and scores. I filtered out enrollments with NULL scores using WHERE e.  score IS NOT NULL, then grouped the records by student to calculate the number of graded courses, average score, and highest score. I used HAVING AVG(e.score) >= 85 to display only students whose average score is at least 85. Finally, I used the RANK() window function to rank the students according to their average scores in descending order and ordered the results by rank.

A2. I used a numeric FOR loop to iterate through course IDs 101 to 115. For each course, I retrieved its code, credits, and maximum student capacity, counted its enrollments, calculated the fill rate, classified demand as low, moderate, or high, and updated the summary counts.

Why this approach runs one query per course: Inside the loop, two separate SELECT statements execute for each course, resulting in repeated database queries. A parameterized explicit cursor that joins COURSES and ENROLLMENTS and groups the results by course would retrieve the course details and enrollment counts together more efficiently, reducing repeated queries.

Section B: Implicit Cursors

B1.I used a single UPDATE statement to set the status to 'Completed' for all graded enrollments (score IS NOT NULL) belonging to Mathematics department. I used a subquery on the COURSES table to identify the relevant course IDs without typing them manually, then used SQL%FOUND to check whether any rows were updated and SQL%ROWCOUNT to display the number of affected enrollments. Finally, I used ROLLBACK to undo the changes and printed a confirmation message.

B2. I declared v_student_id and v_course_id using %TYPE to match the data types of the corresponding columns in the ENROLLMENTS table. I used a DELETE statement with both IDs as conditions to remove only the matching enrollment, then checked SQL%NOTFOUND to determine whether a record was deleted and printed the appropriate message. I tested the block with course IDs 999 and 105, using ROLLBACK after each run to undo the deletion.

Section C: Explicit Cursors and Cursor Attributes

C1.I declared an explicit cursor to retrieve students whose enrollment date is September 1, 2024, and ordered them by GPA in descending order. I used OPEN, FETCH, and CLOSE to process the records one at a time, while student_cursor%NOTFOUND determines when there are no more records to fetch. For each student, I displayed their details and calculated the total number of students and their average GPA, handling the case where no students are found.

C2.I declared an explicit cursor to retrieve employee IDs and salaries, ordered from highest to lowest salary. I used %ISOPEN to check the cursor's status before opening, after opening, and after closing it. I fetched employees one at a time and used %NOTFOUND and %ROWCOUNT to stop the loop after five rows. Finally, I displayed the number of rows fetched.

Section D: Cursor FOR Loops and Cursors with Parameters

D1.I declared a parameterized explicit cursor named course_roster to retrieve students enrolled in a specified course, including their scores and grades, ordered by score from highest to lowest with ungraded students listed last. I used a cursor FOR loop to process courses 101, 103, and 110, then passed each course ID to the parameterized cursor to display its student roster. For each course, I counted total students and graded students, calculated the average of available scores, and handled cases where no students were enrolled or no scores had been graded.

D2.I declared an outer explicit cursor to retrieve all department names and a parameterized cursor that selects employees whose salaries are above a specified minimum in the given department. For each department, I calculated the average salary and staff count, then passed the department name and average salary to the parameterized cursor to display employees earning above the average and the difference between their salaries and the average. I also handled departments with no staff or no employees earning above the average, and maintained a counter to print the total number of employees listed across all departments.

Section E: Cursor Variables

E1.I declared a SYS_REFCURSOR variable to handle different student reports and a v_report variable to select the report type. Using IF/ELSIF, I opened the cursor for the appropriate query: HONOURS students with a GPA of at least 3.7, PROBATION students with a GPA below 3.0, or NEW_INTAKE students enrolled on or after 1 September 2024, with each query using the required sorting order. I used one common FETCH loop to display the student details, printed the total number of rows using v_cursor%ROWCOUNT, and closed the cursor after processing.

Section F: FOR UPDATE and WHERE CURRENT OF

F1. I used an explicit cursor with FOR UPDATE OF score, grade to select enrollments in course 101 that have scores below 80. A cursor FOR loop processes each enrollment, adds 3 points without allowing the score to exceed 100, and recalculates the letter grade using the required grading scale. I used UPDATE ... WHERE CURRENT OF to update the current row and printed each change. After processing all rows, I displayed the total number of enrollments curved and used ROLLBACK to undo the changes for testing.


Section G: Combined Challenge

G1.I used an explicit outer cursor to retrieve all Computer Science courses in course-code order. For each course, a parameterized inner cursor retrieves its enrollments using the course ID. I stored student IDs, names, and scores in collections while counting enrolled and graded students and calculating the minimum, maximum, and average scores inside the loops. A CASE expression assigns the performance label based on the average score. I then compare each graded student's score with the course average and count students below average. Finally, I display a summary showing the number of courses processed, the course with the highest average, and the total number of below-average students.