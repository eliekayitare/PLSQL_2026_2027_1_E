INSY 8311 – PL/SQL Assignment 2
Student: HIRWA Joshua | ID: 28324
The PDF report 28324_Joshua_HIRWAPL_SQL \_ASSIGNMENT2 contains every query and block I wrote, with a screenshot of its output. This README explains, task by task, the approach I used, what I learned and the challenge I faced.

|| PREREQUISITES
-Oracle Database with pluggable database named XEPDB1
-Oracle SQL Developer (Or any other Oracle-compatible SQL Client)
-The class Schema already created with the sample data namely:

**Task A1(a) – Department summary**

Approach used :Started from "DEPARTMENTS" and used a "LEFT JOIN" to "EMPLOYEES" so departments with no staff still appear. "COUNT", "SUM" and "AVG" give the headcount, salary bill and average; "NVL" turns empty results into 0 and "ROUND(..., 2)"formats the average. The course count is a correlated subquery on "COURSES", and the result is ordered by total salary bill, highest first.

**Task A1(b) – Departments over budget**
Approach Used: Joined "DEPARTMENTS" to "EMPLOYEES", grouped by department name and budget, and filtered with "HAVING SUM(salary) > budget". The amount over budget is "SUM(salary) - budget". Only Computer Science qualifies (over by 332,000).

**Task B1 – Variables and formatted output**
Approach Used:
Declared and initialised the variables (course name, credits, start date, heavy-course flag), set the flag with an "IF" on credits >= 3, and printed all four values with "DBMS_OUTPUT.PUT_LINE", formatting the date with "TO_CHAR(..., 'DD-MON-YY')".

**Task B2 – SELECT INTO with %TYPE**
Approach Used: Declared variables with "courses.<column>%TYPE", fetched course 110 (Machine Learning) with "SELECT INTO", printed the four values, and printed "Limited Seats Available!" when "max_students <= 25".

**Task B3 – %ROWTYPE**

Approach Used: Declared "employees%ROWTYPE", fetched the full row for employee 22 with "SELECT \*", and printed her name, department and salary. The hire year comes from "EXTRACT(YEAR FROM hire_date)", and years worked is the current year minus the hire year.

**Task C1 – Commission and salary classification**
Approach Used: Fetched name, commission and salary for employee 23, classified the status with an "IF / ELSIF / ELSE" conditions, and calculated total potential earnings as "salary + salary \* NVL(commission, 0)". George Engineer has no commission, so the result is 79,800.

**Task C2 – Course availability**
Approach Used: Counted enrolments for course 103 with "COUNT" over a "LEFT JOIN" to "ENROLLMENTS", then compared that count with fractions of "max_students" (50% and 80%) in an "IF / ELSIF" chain to give the availability message.

**\*Task C3 – Student age and cohort**

Approach Used: I fetched name, age and enrolment year for student 1020. Age is "TRUNC(MONTHS_BETWEEN(SYSDATE, date_of_birth)/12)". One "IF" chain classifies the age group, and a second "IF" labels the cohort. Tom Clark is 22 (traditional age) and joined in 2024.

**Task D1 – Grade check with CASE**
Approach Used: I fetched the score and stored grade for enrolment 5, computed a letter grade with a searched "CASE" (A >= 90 down to F), and compared it with the stored grade. A "NULL" score maps to "Not yet graded", and the result is "Grade match: YES".

**Task D2 – Building code and budget status**
Approach used : I fetched the Computer Science budget, used a simple "CASE" on the department name to set the building code, and used a searched "CASE" inside "PUT_LINE" for the budget status (Well Funded, Adequately Funded or Underfunded).

**Task D3 – Academic rank and promotion**
Approach Used: I fetched employee 14 (Nina Professor), used a "CASE" on job title (with `LIKE` patterns for technical and administrative staff) to set a rank number and title, then used an "IF" to print "Promotion eligible" only when rank <= 2 and salary < 100000. She is Assistant Professor (rank 3), so she is not yet eligible.

**Task E1 – Simple LOOP over courses**
Approach Used: I used a simple "LOOP" over all courses, fetched course name and credits into variables, and printed them with "DBMS_OUTPUT.PUT_LINE". The loop ends with "EXIT WHEN courses%NOTFOUND".After the loop I calculated and printed total credits (17), total tuition (2,550,000) and average cost per credit.

**Task E2 – Cursor loop for the CS salary report**
Approach Used: I declared a cursor for all employees in the Computer Science department, opened it, and looped through each row with "FETCH INTO". I printed name, salary and hire date, and accumulated total salary and headcount. After the loop, I printed the total salary (1,332,000) and average salary (111,000).

**Task E3 – FOR loop over students**
Approach Used: I used a "FOR" loop over all students, fetched name, date of birth and enrolment year into variables, and printed them with "DBMS_OUTPUT.PUT_LINE". I calculated the age with "TRUNC(MONTHS_BETWEEN(SYSDATE, date_of_birth)/12)" and printed it. The loop automatically ends after the last student.

**Task F – Combined challenge**
Approach Used: Fetched employee 5 into an "employees%ROWTYPE" variable, computed years of service with "MONTHS_BETWEEN", set the service status with an "IF / ELSIF / ELSE" and the pay grade with a "CASE" on salary. This combines variables, conditions and CASE in one block.
Approach (summary query): One SQL statement built on "DUAL" with scalar subqueries to give the Computer Science headcount, salary bill, average, high and low earners, and the highest-paid employee (Amy Professor, 102,000).

**TASK G: SQL**

I wrote one query that shows the Computer Science summary in a single row. It uses small sub-queries on the EMPLOYEES table to get the number of employees (15), total salary (1,082,000), average salary (72,133.33), high earners above 75,000 (5), low earners below 65,000 (4), and the highest paid person (Amy Professor, 102,000). FROM DUAL is Oracle's dummy table, used so the query can return one row. To find the top earner, I sorted salaries from highest to lowest and took the first row with ROWNUM = 1.

**\*CHALLENGES FACED**
-Forgetting the second FETCH causes an endless loop, and dividing by the count needs a zero check.(ON task E2).
-little knowldge and understanding on certain cases.

- little time to Debugg and understand the fixes.

**WHAT I HAVE LEARNED**
-Joins and totals: I learned to use LEFT JOIN with NVL so that departments with no employees or courses still show 0, and to use GROUP BY with HAVING to filter totals.
-Variables: I learned to use %TYPE and %ROWTYPE so my variables always match the table columns.
-Fetching data: I learned that SELECT INTO must return exactly one row, or it gives an error.
-Conditions: I learned that in an IF / ELSIF chain the first true condition wins, so the order matters. I also learned to use CASE for cleaner labels and grades.
-Loops: I learned the simple LOOP with EXIT WHEN, the FOR loop, and the cursor loop with FETCH. Each one needs a clear way to stop.
-Output: I learned to print results with DBMS_OUTPUT.PUT_LINE after SET SERVEROUTPUT ON, and to format numbers and dates with TO_CHAR.
-Testing: I learned to check every result against my code, because a wrong screenshot or a condition that never runs can hide a mistake.

**HOW TO RUN**

1.Connect to the XEPDB1 schema that holds the course tables.
2.Run SET SERVEROUTPUT ON;.
3.Run the SQL for A1(a) and A1(b), then each anonymous block, ending each with /.
4.Compare the output with the screenshots in the PDF.
