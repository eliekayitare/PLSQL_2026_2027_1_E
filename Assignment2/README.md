# Assignment 2: PL/SQL Fundamentals

**Student:** Hornella Murerwa  
**Student ID:** 28229  
**Branch:** `28229_hornella_murerwa_assignment2`  
**Database:** Oracle XEPDB1 - lecturer user  
**Tools used:** Oracle SQL Developer, Visual Studio Code, Windows PowerShell and Git

## 1. About the Assignment

This assignment was my first full practice with PL/SQL after the SQL work from Assignment 1. I used the same XEPDB1 schema and worked with the `STUDENTS`, `COURSES`, `ENROLLMENTS`, `EMPLOYEES` and `DEPARTMENTS` tables.

The assignment started with a short SQL recap and then moved into anonymous PL/SQL blocks using variables, `%TYPE`, `%ROWTYPE`, `SELECT INTO`, `IF / ELSIF / ELSE`, `CASE`, and the three loop types. I used `SET SERVEROUTPUT ON` so I could verify the output from every PL/SQL block in SQL Developer.

## 2. My Approach

I worked through the tasks in the same order as the assignment instead of trying to run the whole file at once. For each task, I copied the query or block into SQL Developer, ran it, checked the result, and saved a screenshot for the report.

I also used earlier tasks to verify later ones. The most important checks were:

- The Computer Science employee count, total salary bill and average salary from A1(a) had to match E2.
- The plain SQL query in G1 had to return the same figures as the PL/SQL WHILE-loop report in E2.
- The totals in E3 had to add up to the 10 students processed by the numeric FOR loop.
- In F1, I checked that Tom was excluded from his own colleague count.

## 3. SQL Recap - Section A

### A1(a)

I used a `LEFT JOIN` between `DEPARTMENTS` and `EMPLOYEES` so departments with no employees would still be displayed. I used a correlated subquery to count courses separately.

The query returned all 6 departments. A useful check was the English department, which appeared with 0 employees and a salary total of 0, while still showing that it offers 1 course.

For Computer Science I obtained:

- Employees: 16
- Total salary bill: RWF 1,147,000
- Average salary: RWF 71,687.50
- Courses: 10

I did not join both `EMPLOYEES` and `COURSES` directly to `DEPARTMENTS` in the same grouped query because that would multiply the employee rows by the course rows for each department. That would make counts and salary totals too large. Counting courses in a correlated subquery avoids that row multiplication.

### A1(b)

Using `GROUP BY` and `HAVING`, only Computer Science was over budget:

- Budget: RWF 750,000
- Salary bill: RWF 1,147,000
- Amount over budget: RWF 397,000

## 4. Variables and Records - Section B

### B1

I declared variables using `VARCHAR2`, `NUMBER`, `DATE` and `BOOLEAN`. Since `DBMS_OUTPUT` cannot print a BOOLEAN directly, I converted the value to the text `TRUE` or `FALSE`.

My output showed:

- Course: Database Management Systems
- Credits: 4
- Semester Start: 01-SEP-24
- Heavy Course: TRUE

### B2

I used `SELECT INTO` and `%TYPE` variables for course 110. The result was Machine Learning, taught by Dr. Thomas, with 4 credits and a maximum of 20 students. Since the capacity was 25 or fewer, the block also printed `Limited seats available!`.

### B3

I used `employees%ROWTYPE` to fetch employee 22 as one record. The output showed Amy Professor in Computer Science, salary RWF 102,000, hire year 2014 and 12 complete years worked.

This task helped me understand why `%ROWTYPE` is useful when I need several columns from the same row instead of declaring a separate variable for every column.

## 5. IF / ELSIF / ELSE - Section C

### C1

For John Manager, the block printed `High-value manager with commission` and calculated total potential earnings of RWF 89,250.00.

### C2

For PL/SQL Programming, the maximum capacity was 25 and the current enrollment was 9. Because 9 is below half of 25, the block correctly printed `Open, plenty of seats available`.

### C3

Tom Clark was calculated as 22 years old, so the block classified him as `Traditional student age`. His enrollment year was 2024, so the separate IF printed `Joined in 2024`.

## 6. CASE Statements - Section D

### D1

Enrollment 5 had a score of 80 and a stored grade of B. The searched CASE also calculated B, so the block printed `Grade match: YES`.

### D2

Computer Science was assigned `BLD-CS | ICT Wing`. Its budget was RWF 750,000, so the budget status was `Well Funded`.

### D3

Nina Professor had the job title Assistant Professor. The searched CASE assigned Rank 3 and `Junior Academic`. Her salary was RWF 88,000, and because Rank 3 does not meet the promotion rule of Rank 2 or better, the block printed `Not eligible for promotion yet`.

## 7. Loops - Section E

### E1 - Basic LOOP

The basic loop added courses in course ID order until the total reached at least 15 credits. The running total reached 17 credits after adding five courses.

Final result:

- Total credits: 17
- Total tuition: RWF 2,550,000
- Average cost per credit: RWF 150,000.00

This showed me that `EXIT WHEN` stops the loop once the condition becomes true, so the result does not have to stop at exactly 15 credits.

### E2 - WHILE Loop

I used an explicit cursor and a WHILE loop to process every Computer Science employee.

The report returned:

- Total employees: 16
- Total salary bill: RWF 1,147,000
- Average salary: RWF 71,687.50
- High earners above RWF 75,000: 5
- Low earners below RWF 65,000: 4
- Highest paid: Amy Professor - RWF 102,000

The first three figures matched A1(a), which gave me a good cross-check that the loop was processing all employees correctly.

### E3 - FOR Loop

The numeric FOR loop processed student IDs 1001 through 1010. It printed each student's GPA, performance label and course-load label.

The final performance counts were:

- Summa Cum Laude: 1
- Magna Cum Laude: 2
- Cum Laude: 2
- Satisfactory: 3
- Probation: 2

These add up to 10 students, which matched the number of IDs processed.

## 8. Combined Challenge - Section F

For employee 5, Tom Engineer, I combined `%ROWTYPE`, service calculations, IF conditions, CASE, a FOR loop and formatted output in one block.

The report showed:

- Years of service: 7.0
- Service status: Senior Staff
- Salary: RWF 80,000
- Pay grade: 3
- Raise status: Raise recommended
- Proposed salary: RWF 88,000
- Department colleagues: 15
- Highest department salary: RWF 102,000
- Colleagues earning more than Tom: 2

I checked the colleague count against the 16 Computer Science employees from A1 and E2. Since Tom is excluded from his own colleague count, 15 was the expected result.

## 9. SQL and PL/SQL Comparison - Section G

G1 reproduced the E2 report using one plain SQL query. It returned the same values:

- Employees: 16
- Total salary: RWF 1,147,000
- Average salary: RWF 71,687.50
- High earners: 5
- Low earners: 4
- Highest paid employee: Amy Professor
- Highest salary: RWF 102,000

For this type of summary, I would normally choose the SQL version because it is shorter and lets Oracle perform the aggregation directly. The PL/SQL WHILE-loop version is more useful when I need to process each employee individually or add procedural logic during each iteration.

## 10. Challenges and Lessons Learned

The biggest challenge was not syntax alone, but making sure I used the exact construct requested in each task. A query can return the correct answer and still miss the point of the exercise if it uses the wrong technique.

A1(a) also made me pay attention to row multiplication. Joining two one-to-many tables to the same department can inflate aggregate results, so separating the course count was important.

For E2, I had to be careful with the explicit cursor: fetch the first row before entering the WHILE loop, then fetch the next row at the end of every iteration. The A1(a) totals gave me a reliable way to verify that the loop had not skipped or counted an employee twice.

E3 required two different classifications for every student and separate counters for the final summary. F1 was the most complete block because several concepts had to work together while still keeping the output readable.

Overall, I became more comfortable reading the data, choosing the correct PL/SQL structure, and checking results instead of only checking whether a block compiled.

## 11. What I Would Improve With More Time

If I had more time, I would test more boundary cases. For example, I would test C2 with enrollment exactly at 50%, exactly at 80%, and exactly at maximum capacity. I would also test D1 with a NULL score and G1 with two employees tied for the highest salary.

I would also refactor some repeated output formatting into reusable procedures once we reach that part of PL/SQL. For this assignment I kept everything in anonymous blocks because that is what the tasks required.
