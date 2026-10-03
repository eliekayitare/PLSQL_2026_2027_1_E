PLSQL\_2026\_2027\_1\_E

1. Introduction

# This assignment focused on the fundamentals of PL/SQL, including variables, `%TYPE`, `%ROWTYPE`, `SELECT INTO`, conditional statements, CASE statements, loops, and `DBMS\_OUTPUT.PUT\_LINE`.


# The work was completed using the existing AUCA database schema containing the `STUDENTS`, `COURSES`, `ENROLLMENTS`, `EMPLOYEES`, and `DEPARTMENTS` tables. I also used SQL queries together with PL/SQL anonymous blocks to retrieve, process, and display information from the database.

# Before testing the PL/SQL blocks, I enabled output using:

# SET SERVEROUTPUT ON;

2. Approach Used

Section A – SQL Recap

# 

# I first worked on the SQL recap before moving to PL/SQL. For the department report, I used a `LEFT JOIN` between `DEPARTMENTS` and `EMPLOYEES` so that departments without employees could still appear in the result.

# 

# I used a correlated subquery to calculate the number of courses offered by each department. This avoided incorrectly multiplying employee rows by course rows when both tables were joined directly.

# For the second query, I used `GROUP BY` and `HAVING` to identify departments whose total salary bill was greater than their budget.

# Section B – Variables and Data Types

# For Section B, I practiced declaring PL/SQL variables and assigning values to them. I used variables for course information, credits, dates, and Boolean values.


# For database column values, I used `%TYPE` so that the variables would use data types consistent with the corresponding database columns.

# I also practiced `%ROWTYPE` by retrieving an entire employee record into one PL/SQL record variable.



Section C – IF/ELSIF/ELSE

# In Section C, I used `SELECT INTO` statements to retrieve employee, course, and student information.

# I then used `IF`, `ELSIF`, and `ELSE` statements to make decisions based on conditions such as salary, commission, course enrollment, and student age.

# For the course availability task, I compared the current enrollment with the maximum capacity to determine the appropriate availability message.

# 

#Section D – CASE Statements

# 

# I used searched CASE statements for situations where several conditions had to be checked, such as converting scores into grades and classifying employee job titles.

# 

# I also used a simple CASE statement for assigning department building codes.

# 

# The CASE expressions helped keep the conditional logic organized and readable.


 Section E – Loops
===

# 

# I practiced the three loop types required by the assignment:

# 

# \* Basic `LOOP`

# \* `WHILE` loop

# \* Numeric `FOR` loop

# 

# For the basic LOOP, I added courses in course ID order and maintained running totals for credits and tuition.

# 

# For the WHILE loop, I processed employees in the Computer Science department and calculated salary statistics.

# 

# For the FOR loop, I processed students from IDs 1001 to 1010 and classified their academic performance and course load.

# 

# Section F – Combined Challenge

# 

# The combined challenge brought together several PL/SQL concepts in one anonymous block.

# 

# I used `%ROWTYPE` to retrieve the employee record, calculated years of service, classified the employee using `IF/ELSIF/ELSE`, and used a CASE expression for the pay grade.

# 

# I then used a FOR loop to examine other employees in the same department and calculate the department statistics.

# 

# Finally, I formatted the results into the employee profile report required by the assignment.

# 

Section G – SQL Comparison

# 

# For the final task, I wrote a normal SQL query that produced the same salary statistics as the E2 PL/SQL report.

# 

# I compared the SQL results with the results produced by the WHILE loop to verify that the calculations were consistent.

# 

# 3. Testing Approach

# 

# I tested the SQL queries and PL/SQL blocks against my XEPDB1 database.

# 

# Before running the PL/SQL blocks, I enabled:

# 

# ```sql

# SET SERVEROUTPUT ON;

# ```

# 

# I checked each task individually rather than running everything as one large block. This made it easier to identify errors and correct them.

# 

# For each task, I checked that:

# 

# 1\. The code compiled successfully.

# 2\. The query returned the expected database records.

# 3\. The conditions produced the appropriate output.

# 4\. The calculations were correct.

# 5\. The displayed output followed the format requested in the assignment.

# 

4. Lessons Learned

# 

# Through this assignment, I learned that PL/SQL allows SQL statements to be combined with programming constructs such as variables, conditions, and loops.

# 

# I learned how `%TYPE` can be used to declare variables based on database column data types and how `%ROWTYPE` can be used to store an entire table row.

# 

# I also learned the difference between basic loops, WHILE loops, and FOR loops and when each type can be useful.

# 

# Another important lesson was the use of `CASE` statements for classification and decision-making.

# 

# I also learned that `DBMS\_OUTPUT.PUT\_LINE` is useful for displaying the results of PL/SQL processing during testing.

# 

# **5.Challenges Faced**

# 

# One challenge I faced was network which is not enough.

# 

# I solved this by buying more much airtime.

# 

# Another challenge was about opening sql developer and then close automatically. This required me to uninstall and then after install it properly.

# 

# I also had to pay attention to the difference between SQL statements and PL/SQL blocks because the assignment required some tasks to be completed using plain SQL while others required anonymous PL/SQL blocks.

# 

# &#x20;**6. Verification and Results**

# 

# After completing the tasks, I compared the outputs of related tasks to make sure the calculations were consistent.

# 

# In particular, I compared the Computer Science department salary results from the A1 query with the E2 WHILE-loop report, as required by the assignment.

# 

# I also compared the E2 PL/SQL results with the SQL query from G1.

# 

# The final outputs and screenshots are included in the PDF report.

# 

# **7. Conclusion**

# 

# This assignment gave me practical experience with the fundamental features of PL/SQL. I practiced using variables, `%TYPE`, `%ROWTYPE`, `SELECT INTO`, conditional statements, CASE expressions, and different types of loops.

# 

# The assignment also helped me understand how SQL and PL/SQL work together when retrieving and processing information from an Oracle database.

# 

# Overall, I gained more confidence in writing anonymous PL/SQL blocks and testing database-processing logic.

# 

# **8. Files Included**

# 

# The Assignment2 folder contains:

# 

# \* `.**sql**` file – SQL and PL/SQL solutions for the assignment.

# \* `**README.md**` – explanation of my approach, lessons learned, and challenges.

# \* `.**pdf**` report – queries/PL/SQL blocks together with screenshots of their outputs.

# 

# The assignment also requires the `.sql`, `README.md`, and PDF report to be placed in the dedicated `Assignment2` folder and submitted through your assigned Git branch. 

# 



