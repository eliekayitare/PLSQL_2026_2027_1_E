INSY 8311 – Assignment 2: PL/SQL Fundamentals

Student Name: Isaro Rubagumya Roxane
Student ID: 28762
Course: INSY 8311 – Database Development with PL/SQL

A1(a) – Department Employee and Course Summary

Approach Used

I used a LEFT JOIN between the departments and employees tables so that all departments could be displayed, including departments with no employees. I used COUNT, SUM, AVG, NVL, GROUP BY, and a subquery to calculate the required employee, salary, and course information.

What I Learned

I learned how aggregate functions can be combined with joins and subqueries to produce a summary of related data.

Challenges Faced

The main challenge was making sure departments with no employees were still included in the result.

A1(b) – Departments Over Budget

Approach Used

I joined the departments and employees tables, grouped the employees by department, calculated the total salary bill, and used HAVING to return only departments where the salary bill was greater than the department budget.

What I Learned

I learned how HAVING is used to filter grouped results after aggregate functions have been calculated.

Challenges Faced

I had to understand when to use HAVING instead of WHERE because the condition depends on an aggregate value.

B1 – Variables and DBMS_OUTPUT

Approach Used

I declared variables for the course name, credits, semester start date, and a Boolean variable. I used an IF statement to determine whether the course was a heavy course based on the number of credits. I displayed the results using DBMS_OUTPUT.PUT_LINE.

What I Learned

I learned how to declare and initialize PL/SQL variables and how to use a Boolean variable inside an IF statement.

Challenges Faced

The main challenge was understanding how the Boolean variable was assigned and then used in the condition.

B2 – Course Information Using %TYPE

Approach Used

I declared variables using %TYPE based on columns from the COURSES table. I used SELECT INTO to retrieve the information for course ID 110 and then checked whether the maximum number of students was limited.

What I Learned

I learned that %TYPE allows a PL/SQL variable to use the same data type as a database column.

Challenges Faced

The assignment description and my actual database data were not identical. Course ID 110 returned Cloud Computing in my database, so I used the actual result from my database rather than changing the data.

B3 – Employee Information Using %ROWTYPE

Approach Used

I used %ROWTYPE to retrieve the complete employee record for employee ID 22. I calculated the employee's complete years of service using the hire date and displayed the required employee information.

What I Learned

I learned that %ROWTYPE can store an entire row from a table and allows the individual columns to be accessed through the row variable.

Challenges Faced

The main challenge was calculating complete years of service correctly from the employee's hire date.

C1 – Employee Salary and Commission

Approach Used

I selected the employee's salary and commission percentage and used IF, ELSIF, and ELSE to classify the employee. I also used NVL when calculating total potential earnings so that a NULL commission would be treated as zero.

What I Learned

I learned how several conditions can be evaluated in sequence and how NVL can be used to handle NULL values.

Challenges Faced

I had to make sure the conditions were placed in the correct order so that the correct employee classification was displayed.

C2 – Course Capacity

Approach Used

I retrieved the course name and maximum capacity, then counted the current enrollments from the ENROLLMENTS table. I compared the enrollment with percentages of the maximum capacity using IF, ELSIF, and ELSE.

What I Learned

I learned how PL/SQL can use calculated values and percentage thresholds to classify data.

Challenges Faced

The challenge was applying the capacity boundaries correctly so that each enrollment level received the correct message.

C3 – Student Age and Enrollment Year

Approach Used

I retrieved the student's date of birth and enrollment date. I calculated the student's age using MONTHS_BETWEEN and extracted the enrollment year using EXTRACT.

What I Learned

I learned how PL/SQL can work with date values and how dates can be used in conditions.

Challenges Faced

The main challenge was calculating the student's complete age rather than using a simple difference between years.

D1 – Grade Verification

Approach Used

I retrieved the score and stored grade for enrollment ID 5. I used a CASE expression to calculate the grade from the score and then compared the calculated grade with the stored grade.

What I Learned

I learned how CASE can be used to classify numerical values into different categories.

Challenges Faced

The stored grade and calculated grade were different. The database returned a score of 85 with a stored grade of A, while the grading rules calculated the score as B. I reported the actual result instead of changing it.

D2 – Department Building and Budget Status

Approach Used

I retrieved the Computer Science department information and used one CASE expression to determine the building code and another CASE expression to determine the budget status.

What I Learned

I learned how CASE expressions can be used for both fixed-value matching and conditional comparisons.

Challenges Faced

The challenge was making sure the correct department and budget ranges were matched to the required output.

D3 – Employee Rank and Promotion Eligibility

Approach Used

I retrieved the employee's name, job title, and salary. I used CASE expressions to assign a rank number and rank title. I then used an IF condition to determine promotion eligibility.

What I Learned

I learned how text values such as job titles can be classified using CASE and pattern matching.

Challenges Faced

The main challenge was ordering the job-title conditions correctly so that the employee received the appropriate rank.

E1 – Course Credits and Tuition Loop

Approach Used

I started with course ID 101 and used a basic LOOP to retrieve consecutive courses. For every course, I added its credits and calculated its tuition using the fixed tuition rate. The loop stopped when the total credits reached at least 15.

What I Learned

I learned how a basic PL/SQL LOOP can repeatedly retrieve and process database records and how EXIT WHEN can stop the loop.

Challenges Faced

The challenge was controlling the loop so that it stopped immediately after the total credits reached the required amount.

E2 – Computer Science Salary Cursor

Approach Used

I created an explicit cursor for employees in the Computer Science department. I opened the cursor, fetched the employee information, processed each employee, and closed the cursor. I calculated the total employees, total salary bill, average salary, high earners, low earners, and highest-paid employee.

What I Learned

I learned the main steps of working with an explicit cursor: OPEN, FETCH, processing the data, and CLOSE.

Challenges Faced

The main challenge was correctly controlling the fetch operation and loop condition while processing all Computer Science employees.

E3 – Student Performance and Course Load

Approach Used

I used a FOR loop to process students from ID 1001 to 1010. For each student, I retrieved the GPA and number of enrollments, classified the student's academic performance and course load, and maintained counters for each category.

What I Learned

I learned how a FOR loop can process multiple records and how CASE statements and counters can be combined in one PL/SQL block.

Challenges Faced

The main challenge was keeping the different performance and course-load counters accurate while processing multiple students.

F1 – Integrated Employee Analysis

Approach Used

I retrieved the complete employee record using %ROWTYPE. I calculated years of service, determined the service status, assigned a pay grade, checked whether a salary raise was recommended, and used a FOR loop to analyze other employees in the same department.

What I Learned

I learned how variables, %ROWTYPE, conditions, CASE, calculations, and loops can be combined to solve a larger PL/SQL problem.

Challenges Faced

The main challenge was combining several calculations and conditions in one anonymous PL/SQL block while keeping the results correct.

G1 – SQL Cross-Check

Approach Used

I used plain SQL aggregate functions to independently calculate the Computer Science employee count, total salary bill, average salary, number of high earners, number of low earners, and highest salary. I also used a separate SQL query to identify the highest-paid employee.

What I Learned

I learned that a PL/SQL result can be independently checked using a normal SQL query. This helps confirm whether the procedural calculations are correct.

Challenges Faced

The main challenge was making sure that the conditions used in the SQL cross-check matched the conditions used in the E2 PL/SQL block.

Overall Lessons Learned

This assignment helped me understand the basic structure and use of PL/SQL anonymous blocks. I practiced variables, %TYPE, %ROWTYPE, SELECT INTO, IF/ELSIF/ELSE, CASE, basic loops, FOR loops, explicit cursors, calculations, and DBMS_OUTPUT.PUT_LINE.

I also learned that it is important to test PL/SQL results against the actual data in the database rather than assuming that the sample values in the assignment description are exactly the same as the values in my database.

Overall Challenges

The main challenges were understanding PL/SQL syntax, working with dates, handling NULL values, controlling loops, using explicit cursors, and checking that the results matched the actual database contents.

Some results in my database were different from values mentioned in the assignment description. For example, course ID 110 returned Cloud Computing in my database, and enrollment ID 5 had a stored grade of A while the score of 85 produced a computed grade of B. I kept the actual results produced by my database.

What I Could Do Better With More Time

If I had more time, I would test each block with additional records and different conditions. I would also add more exception handling, improve the formatting of the output, and make some blocks accept user input instead of using fixed IDs.

Conclusion

The assignment gave me practical experience with PL/SQL variables, conditions, CASE statements, loops, cursors, and SQL cross-checking. By executing and checking each block against my Oracle database, I was able to understand how procedural PL/SQL works together with SQL.