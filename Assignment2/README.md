# Assignment 2 PL/SQL Fundamentals Report

**Student:** Regis Ikaze  
**Student ID:** 28757  
**Course:** INSY 8311 Database Development with PL/SQL  
**Branch:** 28757_ikaze_regis_assignment2  


## Introduction

This assignment was my first step into PL/SQL the procedural extension of SQL which was covering anonymous blocks, variables declared with %TYPE and %ROWTYPE, SELECT INTO, IF/ELSIF/ELSE, CASE expressions and statements, the three loop types (basic LOOP, WHILE and FOR). I wrote and tested every block in Oracle SQL Developer against the same XEPDB1 database used in Assignment 1, and pushed the finished script to my branch using Git Bash.


## Section A. SQL Recap

### A1(a): Department report with employees and courses

**Approach:** For A1(a), I joined DEPARTMENTS with EMPLOYEES using a LEFT JOIN and departments with no employees still appear and I shifted to a correlated subquery for the course count instead of a second JOIN. The correlated subquery runs per department and avoids the multiplication. I also used COUNT(e.employee_id) rather than COUNT(*) so that empty departments correctly show 0, and NVL(SUM(salary), 0) to handle the NULL that SUM returns when there are no employees.
**What I learned:** A single character a space is enough to make two strings different in Oracle. The EMPLOYEES table has one row with 'ComputerScience' (no space), which doesn't match 'Computer Science' (with a space) in DEPARTMENTS, so that row is treated as a separate department. That was why my Computer Science count came out as 15 instead of 16."
**Challenges:** the  EMPLOYEES has 'ComputerScience' (no space) for one row which made it to not join to departments. So the cs employee count one row was not included.

### A1(b): Departments over budget

**Approach:** I prefered to uses an INNER JOIN not LEFT because departments with no employees obviously can't have salaries exceeding a budget. And no NVL needed because we only list departments that have employees.
**What I learned:** Using LEFT JOIN is unnecessarily even though it can work but the query is more complex than needed.
**Challenges:** to choose between to use the LEFT JOIN or the INNER JOIN.


## Section B. Variables, %TYPE, %ROWTYPE, DBMS_OUTPUT

### B1: Variables and formatted output

**Approach:** I declares four variables to use them to look whether the course is "heavy" and printed them in the required format. The boolean was converted to text first because dbms_output can't print a boolean directly.
**What I learned:** declaring variables with the v_ prefix like v_course_name, v_credits and others. is an Excellent habit because It prevents naming conflicts with column names and makes the code more readable.
**Challenges:** to choose the best approach to use between if statement wich is more redable and cases which are more simple.

### B2: SELECT INTO with %TYPE

**Approach:** i used SELECT INTO and variables declared with %TYPE, fetch the course name, instructor, credits and max_students of course_id 110 (Machine Learning) and print them when the course has 25 or fewer seats (max_students) and also print 'Limited seats available!'.
**What I learned:** the importance of %TYPE which allow us our variables from conflicting with table datatype and also that SELECT column order must match INTO variable order.
**Challenges:** the SQL Developer Script Output column is narrow leading to line wrapped

### B3: %ROWTYPE with employees

**Approach:** I Declare a variable of type employees%ROWTYPE and fetch the full row for employee_id 22 (Amy, Full Professor) into it. after i Printed her full name, department, salary and hire year (using EXTRACT(YEAR FROM hire_date)). and after i calculated and printed how many complete years she has worked at the university.
**What I learned:** In a procedural language, you write step by step instructions the exact sequence of actions the program must take.
**Challenges:** The challenge was trusting that TRUNC would give me complete years rather than ROUND. the actual elapsed time is about 12.6 years, so TRUNC correctly returns 12.


## Section C. IF / ELSIF / ELSE

### C1: Employee Commission Checker

**Approach:** I fetch employee_id 1 (John Manager) Using IF/ELSIF/ELSE and printed the text basing exactly one of the commission_pct and finally the employee's total potential earnings.
**What I learned:** to never use = NULL for null comparisons  always use IS NULL / IS NOT NULL.
**Challenges:** The main challenge was ordering the IF/ELSIF branches correctly. If I had put the salary > 80,000 check first without also confirming commission_pct IS NOT NULL, the logic would have misfired on employees with no commission. Putting the commission check first ensured each branch was mutually exclusive.

### C2: Course Availability Check

**Approach:** I wrote a PL/SQL anonymous block that declares a %ROWTYPE variable for the course and a NUMBER for the enrollment count and then used two separate SELECT INTO statements where one  was to fetch course 103's details and another was to count its enrollments. After printing the basics, i used a four branch IF/ELSIF/ELSE chain where later branches implicitly inherit earlier negations and printed exactly one status message based on which branch matched.
**What I learned:** in an IF/ELSIF chain, each branch automatically inherits the opposite of all previous conditions, so branch two doesn't need to check >= max * 0.5 because branch one already failed.
**Challenges:** interpreting ambiguous boundary conditions, because the task said "between X and Y" and "above X but below Y" without clarifying whether the endpoints were inclusive or exclusive, i had to make a reasoned choice about < versus <=

### C3: Student Age Check

**Approach:** I wrote a PL/SQL anonymous block that declares a %ROWTYPE variable for the student, plus NUMBER variables for age and year. I fetched Tom Clark's full record with SELECT INTO, then computed his age using TRUNC(MONTHS_BETWEEN(SYSDATE, date_of_birth) / 12) and his enrollment year using EXTRACT(YEAR FROM enrollment_date). I printed his basic info, then used two separate IF structures a three-branch IF/ELSIF/ELSE for age classification and a two-branch IF/ELSE for the enrollment-year note.
**What I learned:** EXTRACT(YEAR FROM date) requires the word FROM, not a comma, which is an easy syntax trap to fall into.
**Challenges:** using two separate IF statements instead of one chain, since the task explicitly said "in a separate IF" and it would have been tempting to merge them into a single decision tree.


## Section D. CASE Statements and Expressions

### D1: Score to Grade Conversion

**Approach:** I wrote a PL/SQL anonymous block that declares an enrollments%ROWTYPE variable and a VARCHAR2 for the computed grade. I fetched enrollment_id 5 with SELECT INTO, then assigned a searched CASE expression to the variable using short circuit threshold checks with a NULL branch first. I printed the enrollment details using NVL(TO_CHAR(...), 'NULL') for safety, then compared the computed grade against the stored grade with an IF/ELSE.
**What I learned:** I learned that assigning the CASE result to a variable first rather than embedding it directly inside the PUT_LINE, is cleaner because the value is used twice once for printing and once for the match check.
**Challenges:** avoiding the temptation to write each grade band with explicit ranges like BETWEEN 80 AND 89.99, which would have been verbose and error prone.

### D2: Department Building Codes

**Approach:** I wrote a PL/SQL anonymous block declaring a departments%ROWTYPE variable plus two VARCHAR2 variables for building code and budget status. I fetched the Computer Science row with SELECT INTO, then used a simple CASE on department_name to assign the building code and a searched CASE on budget to assign the budget status and printed the department name, building code, budget and budget status.
**What I learned:** I can learned that a simple CASE is the right tool when matching one value against a list of exact options, since it avoids repeating the column name in every branch and reads like a switch statement.
**Challenges:**getting the string matching exactly right, including the case sensitive department name 'Computer Science' and the pipe character "|" inside the output string, which had to stay as a literal rather than become a concatenation operator.

### D3: Job Title Rank

**Approach:** I wrote a PL/SQL anonymous block declaring an employees%ROWTYPE variable plus NUMBER and VARCHAR2 variables for rank and rank title. I fetched employee_id 14 with SELECT INTO, then used a searched CASE on job_title with LIKE and OR patterns to assign the numeric rank, and a simple CASE on that rank to assign the rank title. I printed the employee details, then used a single IF with AND to check promotion eligibility.
**What I learned:** I remembered that Oracle's LIKE is case sensitive by default, so '%developer%' would not match 'Developer' keeping the capital letters exact was essential.
**Challenges:** combining two LIKE conditions with OR inside a single WHEN branch while keeping the precedence correct with only OR inside the branch, no parentheses were needed, but it was worth confirming.


## Section E. Loops

### E1: Basic LOOP, Tuition Fee Calculator

**Approach:** I wrote a PL/SQL anonymous block declaring a course name variable, a credits variable, a counter starting at 101, running totals for credits and cost, a constant for the per credit rate and an average cost variable. I used a basic LOOP with EXIT WHEN v_total_credits >= 15 at the top, fetched each course by course_id with SELECT INTO, accumulated the running totals, printed a per iteration line with TO_CHAR(..., '999,999,999') for thousands separators, and incremented the counter at the bottom. After the loop I computed and printed the final totals and the average cost per credit.
**What I learned:** I also learned that the >= 15 comparison matters: using > 15 instead would have processed one extra course (106, Algorithms) and pushed the total to 21, which would have been wrong.
**Challenges:** formatting the cost correctly so it matched the sample output, which required TO_CHAR with a comma separated mask rather than a plain number.

### E2: WHILE Loop Department Salary Report

**Approach:** I declared an explicit cursor over Computer Science employees selecting first name, last name and salary, plus a %ROWTYPE variable to hold each row and several accumulators for totals, counts, top salary and average. I opened the cursor, primed the first fetch, then used a WHILE c_emps%found LOOP where I incremented totals, counted high and low earners with two IF statements, updated the highest paid tracker with a > comparison, and fetched the next row at the bottom of the loop. After closing the cursor, I computed the rounded average and printed the report.
**What I learned:** I can learn that the canonical WHILE plus cursor pattern has a strict order that cannot be shuffled: open the cursor, prime the first fetch before the loop, enter WHILE c_cursor%found LOOP, process the current row, fetch the next row at the bottom, then close after the loop.
**Challenges:** remembering to use WHILE c_emps%found LOOP rather than EXIT WHEN, since the task specifically required a WHILE loop and mixing in EXIT WHEN would have violated the requirement.

### E3: FOR Loop Academic Performance Table

**Approach:** I wrote a PL/SQL anonymous block with fetch variables for first name, last name and GPA, a count variable for enrollments, two label variables and five counters for the summary. Inside a numeric FOR loop from 1001 to 1010, I fetched each student's name and GPA with SELECT INTO, counted their enrollments with SELECT COUNT(*), assigned a performance label with a searched CASE expression on GPA, assigned a load label with a second searched CASE expression on enrollment count, printed a formatted row and incremented the matching counter using a simple CASE statement. After the loop I printed the total students and the count per performance label.
**What I learned:** I learned that using a simple CASE statement to increment the right counter is cleaner than a five branch IF/ELSIF chain.
**Challenges:** I had to reason about how many enrollments each student actually had, since the E3 deletion in Assignment 1 removed some rows and the counts had to be fetched live rather than assumed.


## Section F. Combined Challenge

### F1: Employee Profile Report

**Approach:** I built Section F as a single PL/SQL anonymous block with four sequential steps like fetching Tom Engineer's full row with %ROWTYPE and classifying his service with IF/ELSIF/ELSE, assigning a pay grade with a searched CASE and a raise recommendation with an IF, looping over his colleagues with a cursor FOR loop to count them, track the highest salary and count who earn more and finally printing the report in the required layout with TO_CHAR formatting.
**What I learned:** excluding Tom via employee_id != v_employee.employee_id in the cursor's WHERE clause makes the colleague count correct by construction rather than relying on a post loop subtraction.
**Challenges:** designing the pay grade bands sensibly, since the task left them open and documenting them in a comment so the choice was transparent.


## Section G. SQL Comparison

### G1: SQL equivalent of E2

**Approach:** I wrote G1 as a single plain SQL query over dual where each reported figure is its own scalar subquery: COUNT(*), SUM(salary), ROUND(AVG(salary), 2), two conditional SUM(CASE WHEN ... THEN 1 ELSE 0 END) counters for high and low earners, a scalar subquery for the highest-paid name filtered on salary = (SELECT MAX(salary) ...) AND rownum = 1, and a final scalar subquery for MAX(salary).
**Comparing SQL vs PL/SQL:** For a pure aggregation report like this, I would use the SQL version in practice. It runs as a single set based statement that Oracle can optimise, whereas the PL/SQL version fetches rows one at a time and accumulates manually. The SQL version is also shorter and, aside from the highest paid subquery, easier to read. However, the PL/SQL version becomes the better choice when the logic needs to go beyond aggregation. For a summary like the Computer Science salary report, SQL wins on simplicity and speed while PL/SQL wins on flexibility when the rules grow complex.
**What I learned:** I learned that SUM(CASE WHEN salary > 75000 THEN 1 ELSE 0 END) is the SQL equivalent of an in-loop counter increment, and that COUNT(CASE WHEN ... THEN 1 END) would also work because COUNT ignores the NULL from a missing ELSE.

**Challenges:** accepting the repetition of WHERE department = 'Computer Science' seven times in the FROM dual version, which is verbose but explicit and guaranteed to work.
