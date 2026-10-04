**Student:** Linda Rabia (29731)

**INSY 8311 Database Development with PL/SQL**
**Assignment 2: PL/SQL Fundamentals (Variables Conditions and Loops)**

**Branch** 29731_linda_rabia_assignment2
**Database** Oracle 21c XE
**PDB / Schema** linda / lecturer
**Tool** Oracle SQL Developer
**Script** 29731_linda_rabia_assignment2.sql

**1. Overview**

**Assignment Structure**

This assignment moves from plain SQL into PL/SQL. It has seven sections. Section A covers SQL recap including joins aggregates and GROUP BY / HAVING with tasks A1(a) and A1(b). Section B covers variables %TYPE %ROWTYPE and DBMS_OUTPUT with tasks B1 B2 and B3. Section C covers IF / ELSIF / ELSE with tasks C1 C2 and C3. Section D covers CASE statements and expressions with tasks D1 D2 and D3. Section E covers loops including basic LOOP WHILE and FOR with tasks E1 E2 and E3. Section F covers a combined challenge with task F1. Section G covers SQL versus PL/SQL comparison with task G1.

**Task Format**

Each task below follows the same format of Approach Output Lessons learned and Challenges. The query or block for every task is in the .sql file under a matching TASK header. Screenshots are stored in the screenshots folder.

**How to Run**

To run this assignment you open 29731_linda_rabia_assignment2.sql in SQL Developer connected to Linda PDB Lecturer. You run SET SERVEROUTPUT ON first since it is the first line of the script. You then run each task on its own by selecting the block and pressing F5 for PL/SQL blocks or Ctrl+Enter for the plain SELECT statements in Sections A and G.

**Section A SQL Recap**

**Task A1(a) Department summary**

**Approach**

For the approach I started from departments and used a LEFT JOIN to an inline view that aggregates employees per department for count total and average salary. The left join keeps departments with no employees. I counted courses with a correlated subquery because joining courses directly would multiply employee rows by course rows and inflate the salary totals. I wrapped aggregates in NVL to show 0 instead of NULL for empty departments and rounded the average to 2 decimals. I sorted by total salary bill in descending order.

**Output**

For the output six departments are returned. Computer Science has the largest bill with 15 employees and 1,082,000. English has no employees but still appears with 0 employees and 1 course which confirms the left join works.

**Lessons Learned**

For lessons learned I found that you should aggregate each child table separately either in an inline view or a subquery before combining counts from two different one to many relationships. NVL is needed after an outer join because missing matches come back as NULL not 0.

**Challenges**

For challenges the main difficulty was avoiding the row multiplication problem when both employee and course counts were needed in one query. I also had to remember that ORDER BY can use a column alias such as total_salary_bill.

**Task A1(b) Departments over budget**

**Approach**

For the approach I joined departments to employees grouped by department name and budget and filtered the groups with HAVING SUM(e.salary) > d.budget. I calculated over_budget as SUM(e.salary) minus d.budget and sorted it in descending order.

**Output**

For the output only Computer Science is over budget with a budget of 750,000 against a salary bill of 1,082,000 which is 332,000 over.

**Lessons Learned**

For lessons learned WHERE filters rows before grouping while HAVING filters groups after aggregation. A condition on SUM can only go in HAVING. Every non aggregated column in the SELECT such as d.budget must also appear in GROUP BY.

**Challenges**

For challenges I had to remember to add d.budget to GROUP BY so the comparison and the subtraction were valid.

**Section B Variables %TYPE %ROWTYPE and DBMS_OUTPUT**

**Task B1 Variables and DBMS_OUTPUT**

**Approach**

For the approach I declared variables of several types including VARCHAR2 NUMBER DATE and BOOLEAN. I set v_is_heavy to TRUE when credits are 3 or more. I converted the boolean to text TRUE or FALSE with IF then printed a formatted report with DBMS_OUTPUT.PUT_LINE. I formatted the date with TO_CHAR(v_semester_start 'DD-MON-YY').

**Output**

For the output the report shows Credits 4 Semester Start 01-SEP-24 and Heavy Course TRUE.

**Lessons Learned**

For lessons learned DBMS_OUTPUT.PUT_LINE accepts only strings and values that convert implicitly not BOOLEAN. A boolean must be converted manually first. DATE '2024-09-01' is an unambiguous date literal that does not depend on session NLS settings.

**Challenges**

For challenges printing the BOOLEAN variable directly fails so I added an extra conversion step. NUMBER(1) can only hold a single digit so it is fine for credits but would break on larger values.

**Task B2 SELECT INTO and %TYPE**

**Approach**

For the approach I declared each variable with table.column%TYPE so it always matches the column definition. I used SELECT INTO to fetch course 110 and printed the details. I added a warning when max_students is less than or equal to 25. I wrapped the block in an EXCEPTION WHEN NO_DATA_FOUND handler.

**Output**

For the output Credits is 4 Max Students is 20 and the Limited seats available message is shown.

**Lessons Learned**

For lessons learned %TYPE keeps the code correct if a column datatype or size changes later so there are no hard coded types to maintain. SELECT INTO expects exactly one row. Zero rows raises NO_DATA_FOUND and more than one raises TOO_MANY_ROWS.

**Challenges**

For challenges matching the order of the selected columns with the order of the INTO variables was tricky. I also had to decide which exceptions to handle. Here only NO_DATA_FOUND is handled since course_id is unique.

**Task B3 %ROWTYPE and date arithmetic**

**Approach**

For the approach I used employees%ROWTYPE to fetch the whole row for employee 22 in one SELECT star. I pulled the hire year with EXTRACT(YEAR FROM ...). I calculated complete years of service with TRUNC(MONTHS_BETWEEN(SYSDATE hire_date) / 12).

**Output**

For the output Salary is 102,000 hire year is 2014 and there are 12 complete years of service.

**Lessons Learned**

For lessons learned a %ROWTYPE record gives access to every column through dot notation such as v_emp.salary without declaring each variable. MONTHS_BETWEEN divided by 12 with TRUNC gives true complete years. Subtracting hire year from current year would be wrong for people who have not yet had their anniversary this year.

**Challenges**

For challenges choosing the correct way to calculate years of service was difficult. The result depends on SYSDATE so the output will change when the script is run on a different date.

**Section C IF / ELSIF / ELSE**

**Task C1 Employee commission checker**

**Approach**

For the approach I fetched employee 1 into a %ROWTYPE record. I built a four way IF / ELSIF / ELSE that combines commission presence using IS NOT NULL with salary thresholds of 80,000 and 90,000. I calculated total potential earnings with NVL(commission_pct 0) so employees without commission do not produce NULL.

**Output**

For the output the result is High value manager with commission with total potential earnings of 89,250.

**Lessons Learned**

For lessons learned NULL cannot be tested with equals so you use IS NULL or IS NOT NULL. The order of ELSIF branches matters because the first true branch wins. NVL protects arithmetic from NULL since anything plus NULL equals NULL.

**Challenges**

For challenges laying out the conditions so each combination of commission and salary was covered without overlap was the main difficulty.

**Task C2 Course availability check**

**Approach**

For the approach I fetched the capacity of course 103 from courses then counted enrolments with COUNT star on enrollments. I compared enrolment against fractions of capacity at 50% 80% and 100% to pick the message. I used multiplication such as max_students times 0.5 rather than division for the comparisons.

**Output**

For the output Capacity is 25 enrolment is 9 and the message is Open plenty of seats available.

**Lessons Learned**

For lessons learned a block can use several SELECT INTO statements each feeding a different variable. COUNT star always returns exactly one row so it never raises NO_DATA_FOUND. Only the first query needs that handler.

**Challenges**

For challenges choosing the boundaries so that a full course where enrolled equals max falls into the final ELSE branch was the main difficulty.

**Task C3 Student age check**

**Approach**

For the approach I fetched student 1020 with %ROWTYPE and computed age from date_of_birth using MONTHS_BETWEEN. I used IF / ELSIF / ELSE with BETWEEN 18 AND 25 for age categories. I used a second IF on the enrolment year with EXTRACT(YEAR ...) for a cohort message.

**Output**

For the output the result is Traditional student age Joined in 2024 Age 22 years.

**Lessons Learned**

For lessons learned BETWEEN is inclusive on both ends so 18 and 25 are both in the traditional band. Independent IF blocks can run one after another to produce several pieces of output from the same record.

**Challenges**

For challenges making sure the age brackets do not leave gaps or overlap was the main difficulty with categories of under 18 18 to 25 and over 25.

**Section D CASE Statements and Expressions**

**Task D1 Score to grade conversion**

**Approach**

For the approach I read the score and stored grade from enrollments for enrollment 5. I used a searched CASE statement with the NULL check first then thresholds from 90 down to 60. I compared the computed grade with the stored grade and reported a match or mismatch.

**Output**

For the output Stored grade is B computed grade is B and Grade match is YES.

**Lessons Learned**

For lessons learned a searched CASE evaluates top to bottom and stops at the first true WHEN so thresholds must go from highest to lowest. Putting IS NULL first stops a missing score from falling through to F. A CASE statement without an ELSE raises CASE_NOT_FOUND if nothing matches so I included an ELSE.

**Challenges**

For challenges handling NULL scores and grades safely in both the CASE and the final comparison was the main difficulty.

**Task D2 Department building codes**

**Approach**

For the approach I used a simple CASE expression with CASE v_dept_name WHEN to map each department to a building code and wing. I used a searched CASE expression to classify budget status with Well Funded above 600,000 Adequately Funded from 400,000 and otherwise Underfunded. I assigned both results directly to variables.

**Output**

For the output Budget is 750,000 building is BLD-CS ICT Wing and status is Well Funded.

**Lessons Learned**

For lessons learned simple CASE tests one value against constants for equality only. Searched CASE allows any condition including ranges. A CASE expression returns a value and can be used in an assignment while a CASE statement executes statements.

**Challenges**

For challenges choosing which form of CASE fits each requirement and being careful with the boundary values of greater than versus greater than or equal to was the main difficulty.

**Task D3 Job title rank**

**Approach**

For the approach I fetched employee 14 and used a searched CASE statement on job_title. Each WHEN sets both a numeric rank and a rank title. Combined patterns use LIKE '%Developer%' OR LIKE '%Engineer%' for technical staff. A final IF marks the employee promotion eligible only when rank is less than or equal to 2 and salary is less than 100,000.

**Output**

For the output the result is Junior Academic with salary 88,000 and Not eligible for promotion yet. Rank 3 is outside the eligible range of rank less than or equal to 2.

**Lessons Learned**

For lessons learned a CASE statement branch can contain several statements such as v_rank := ... and v_rank_title := .... LIKE with percent wildcards handles job titles that vary but share a keyword. The order of WHEN clauses matters when patterns could overlap.

**Challenges**

For challenges setting two variables per branch while keeping the CASE readable was hard . Getting the exact job title strings right was also important since a typo silently falls through to the ELSE rank.

**Section E Loops**

**Task E1 Basic LOOP tuition fee calculator**

**Approach**

For the approach I used a basic LOOP with EXIT WHEN to add courses starting at course_id greater than or equal to 101 until total credits reach at least 15. I moved to the next course using SELECT MIN(course_id) ... WHERE course_id > current. This works even when course IDs have gaps. I used a CONSTANT for the fee per credit of RWF 150,000 and printed the running total and cost at each step. I put an inner BEGIN ... EXCEPTION block inside the loop so a missing row cannot stop the whole loop.

**Output**

For the output Final total credits is 17 total tuition is RWF 2,550,000 and average cost per credit is RWF 150,000.

**Lessons Learned**

For lessons learned a basic LOOP has no built in end condition so EXIT WHEN is essential. Without it the loop never stops. The exit test happens before adding the next course. The loop therefore overshoots the 15 credit target and ended at 17 because the last added course pushed the total past 15. CONSTANT values prevent accidental changes to important figures such as the fee rate.

**Challenges**

For challenges stepping through course IDs that are not continuous rather than simply adding 1 to the ID was difficult. Guarding against an infinite loop by exiting when no further course exists with v_course_id IS NULL was also important. The TO_CHAR mask of '999,999,999' pads the number with leading spaces and an FM prefix would remove them.

**Task E2 WHILE loop department salary report**

**Approach**

For the approach I declared an explicit cursor for Computer Science employees ordered by salary in descending order. I used the priming fetch pattern with FETCH once before the loop then WHILE c_cs_emps%FOUND LOOP with another FETCH as the last statement of the loop body. I accumulated total employees total salary high earners above 75,000 low earners below 65,000 and the top earner. I guarded the average calculation with IF v_total_emps > 0 to avoid division by zero.

**Output**

For the output High earners is 5 low earners is 4 and the highest paid is Amy Professor with RWF 102,000.

**Lessons Learned**

For lessons learned with a WHILE loop and an explicit cursor I control OPEN FETCH and CLOSE myself. The second FETCH inside the loop is critical. Forgetting it causes an infinite loop. Counters and running totals are the standard way to build a report row by row in PL/SQL.

**Challenges**

For challenges getting the fetch order correct with one fetch before the loop and one at the end of each pass was difficult. Making the top earner logic start with v_top_salary := 0 so the first employee always replaces it was also important.

**Task E3 FOR loop academic performance table**

**Approach**

For the approach I used a numeric FOR i IN 1001 .. 1010 loop. The loop variable is declared and managed automatically. For each ID I fetched the student name and GPA counted enrolments then classified performance as Summa Magna Cum Laude Satisfactory or Probation and course load as Under enrolled Normal or Full. I kept a counter per category and printed a summary at the end. I placed an inner BEGIN ... EXCEPTION WHEN NO_DATA_FOUND THEN NULL block inside the loop so unknown IDs are skipped silently.

**Output**

For the output the summary counts visible in the output are Cum Laude 2 Satisfactory 3 and Probation 2.

**Lessons Learned**

For lessons learned a FOR loop is the cleanest choice when the number of iterations is known in advance. No manual counter or exit condition is needed. A nested block lets an error in one iteration be handled locally so the loop can continue to the next student.

**Challenges**

For challenges student IDs in the range might not all exist so I needed the inner exception handler. Keeping the category boundaries of 3.9 3.7 3.5 and 3.0 in the right order so each GPA lands in exactly one band was also difficult.

**Section F Combined Challenge**

**Task F1 Employee profile report**

**Approach**

For the approach this task combines everything from the earlier sections in one block for employee 5. For the profile I fetched the row with %ROWTYPE and computed years of service with MONTHS_BETWEEN then assigned a service status of Probationary Confirmed or Senior Staff with IF. For salary analysis I used a CASE expression for pay grade from 1 to 5 and an IF to recommend a 10% raise when service exceeds 3 years and salary is below 85,000. For the department summary I used a cursor FOR loop over the employee colleagues excluding the employee to count them find the highest salary and count how many earn more. For the report I printed a formatted profile using DBMS_OUTPUT.

**Output**

For the output Tom Engineer with ID 5 in Computer Science as Software Engineer hired 15-SEP-19 with 7.1 years is Senior Staff with salary RWF 80,000 pay grade 3 and Raise recommended with proposed salary RWF 88,000. There are 14 department colleagues and the department highest salary is RWF 102,000.

**Lessons Learned**

For lessons learned real tasks combine record types IF CASE and loops and each feature has its own natural use with IF for decisions CASE for classification and loops for repeated work. A cursor FOR loop with FOR r IN (SELECT ...) opens fetches and closes the cursor automatically so it is shorter and safer than a manual WHILE loop. Parameterising the loop with v_emp.department makes the report reusable for any employee.

**Challenges**

For challenges excluding the employee from their own colleague count with employee_id <> v_emp.employee_id was difficult. Formatting the report neatly with TO_CHAR masks for the salary figures was also challenging. Keeping the several steps organised so each variable is set before it is used was important.

**Section G SQL Comparison**

**Task G1 SQL equivalent of the E2 WHILE loop report**

**Approach**

For the approach I replaced the whole procedural loop with a single SELECT. An inline view uses conditional aggregation with SUM(CASE WHEN salary > 75000 THEN 1 ELSE 0 END) to produce the totals average and high and low earner counts in one pass. A second inline view finds the top earner using ORDER BY salary DESC FETCH FIRST 1 ROW ONLY. The two single row results are combined with a CROSS JOIN.

**Output**

For the output the result matches E2 exactly with 15 employees total salary bill of 1,082,000 average of 72,133.33 5 high earners 4 low earners and Amy Professor as the highest paid.

**Lessons Learned**

For lessons learned anything that can be expressed as a set based query is usually shorter and faster than a row by row loop because the database does the work in one pass instead of switching between the SQL and PL/SQL engines for each row. SUM(CASE ...) is the SQL way to do what counters and IF statements do inside a loop. PL/SQL is still the right tool when the logic needs step by step control formatted text output or multiple dependent statements.

**Challenges**

For challenges working out how to get the top earner name with aggregates was difficult since an aggregate alone cannot return it. The separate inline view with FETCH FIRST solved this. If two employees tied for the top salary FETCH FIRST 1 ROW ONLY would pick one arbitrarily and so does the E2 loop since it keeps the first one it meets.

**Overall Reflections**

**Choosing the Right Construct**

Pick the right construct. Use IF for decisions CASE for classification FOR when the count is known and WHILE or basic LOOP when the end depends on a condition.

**Handling NULL Values**

Mind NULL by using IS NULL NVL and putting NULL checks first in CASE or IF chains.

**Anchoring Variables**

Anchor your variables with %TYPE and %ROWTYPE to make blocks more robust to schema changes.

**Handling Exceptions**

Handle exceptions where they happen. NO_DATA_FOUND handlers including nested blocks inside loops stop one missing row from breaking a whole run.

**Avoiding Infinite Loops**

Check for infinite loops. Every loop needs a clear exit through EXIT WHEN a final FETCH or a bounded FOR range.

**Preferring SQL When Possible**

Prefer SQL when it is enough. Section G showed that one well written query can replace a whole procedural block.

**Repository Contents**

**Files Included**

The repository contains the file 29731_linda_rabia_assignment2.sql which holds all queries and PL/SQL blocks from A1 to G1. It also contains this README file and a screenshots folder with output screenshots for each task including A1_a.PNG A1_b.PNG B1.PNG B2.PNG B3.PNG C1.PNG C2.PNG C3.PNG D1.PNG D2.PNG D3.PNG E1.PNG E2.PNG E3.PNG F1.PNG and G1.PNG.