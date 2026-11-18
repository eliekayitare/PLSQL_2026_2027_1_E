# PLSQL_2026_2027_1_E 
Student Name: gatete jimmy
Student ID: 29658
Branch: [29658_gatete_jimmy_assignment2]
1. Introduction
This assignment focuses on the fundamentals of PL/SQL using the existing AUCA database schema. The assignment covers SQL recap, variables, %TYPE, %ROWTYPE, SELECT INTO, conditional statements, CASE statements, and different types of loops.
The work was completed using the STUDENTS, COURSES, ENROLLMENTS, EMPLOYEES, and DEPARTMENTS tables in the XEPDB1 database.

2. Approach Used
I completed the assignment section by section, starting with the SQL recap in Section A and then progressing through the PL/SQL tasks.
Section A – SQL Recap
I used SQL queries to:
1.Produce a department summary.
2.Count employees and calculate total and average salaries.
3.Count courses offered by each department.
4.Identify departments whose salary bill is greater than their budget.
I used a LEFT JOIN for employees and a correlated subquery for counting courses as required by the assignment.
Section B – Variables and Data Types
I practiced:
1.Declaring and initializing PL/SQL variables.
2.Using DBMS_OUTPUT.PUT_LINE.
3.Using %TYPE to declare variables based on table columns.
4.Using SELECT INTO.
5.Using %ROWTYPE to retrieve a complete employee record.
Section C – Conditional Statements
I used IF, ELSIF, and ELSE statements to:
1.Check employee commission and salary conditions.
2.Determine course availability.
3.Classify a student's age and enrollment year.
Section D – CASE Statements
I used both searched and simple CASE statements to:
Convert scores into letter grades.
Assign department building codes and budget statuses.
Classify employees according to their job titles.
Section E – Loops
I practiced the three loop types required in the assignment:
Basic LOOP
WHILE loop
Numeric FOR loop
The loops were used for tuition calculation, the Computer Science salary report, and the academic performance table.
Section F – Combined Challenge
I combined several PL/SQL concepts in one employee profile report. This included %ROWTYPE, service-year calculation, IF/ELSIF/ELSE, CASE, salary analysis, and a FOR loop for department analysis.
Section G – SQL Verification
I used a plain SQL query to calculate the Computer Science salary statistics and compared its results with the results from the E2 PL/SQL loop.
3. Testing Process
Before running the PL/SQL blocks, I enabled server output using:
SET SERVEROUTPUT ON;
I tested each section individually in Oracle against the XEPDB1 database.
For each task, I checked that:
1.The SQL or PL/SQL code compiled successfully.
2.The block executed without errors.
3.The output matched the requirements in the assignment.
4.Calculated values were based on the database records rather than hardcoded values.
For Section E2, I compared the Computer Science salary totals with the corresponding values from Section A1(a).
For Section G1, I compared the SQL results with the E2 PL/SQL results.
My actual testing observations
[Write here what actually happened when you tested your code. For example, mention any errors you encountered, which task caused the error, and how you fixed it.]
4. Lessons Learned
Through this assignment, I learned how PL/SQL combines SQL with procedural programming concepts.
Some of the main things I learned were:
How to declare and initialize PL/SQL variables.
How %TYPE can be used to match a variable to a table column's data type.
How %ROWTYPE can store an entire table row.
How SELECT INTO retrieves database values into PL/SQL variables.
How IF/ELSIF/ELSE can be used to make decisions.
How simple and searched CASE statements work.
How to use basic, WHILE, and FOR loops.
How DBMS_OUTPUT.PUT_LINE can be used to display PL/SQL results.
How to combine SQL queries and procedural logic in an anonymous block.
5. Challenges Faced
[Describe the challenges you actually experienced.]
For example:
A problem with a SQL query
A problem with a loop
Difficulty formatting DBMS_OUTPUT
A Git/GitHub problem
A problem comparing E2 with A1(a)
How I solved the challenges
I try to ask I some of them
6. Git Workflow
I used a dedicated Git branch for this assignment following the required naming convention:
29658_gatete_jimmy_assignment2
I worked on the assignment using incremental commits for the different sections rather than using one final commit.
The major commits were:
Section A – SQL recap
Section B – Variables and row types
Section C – Conditional statements
Section D – CASE statements
Section E – Loops
Section F – Employee profile report
Section G – Salary report query
Final report and README
The assignment was pushed to the dedicated branch and not to the main branch.
7. Conclusion
This assignment helped me understand the basic structure of PL/SQL and how procedural programming can be combined with SQL. I gained practical experience with variables, conditional statements, CASE, loops, cursors, %TYPE, %ROWTYPE, and output formatting.
I also learned the importance of testing each PL/SQL block against the actual database and verifying that different approaches produce consistent results.
