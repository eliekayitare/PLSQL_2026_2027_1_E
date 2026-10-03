# PLSQL_2026_2027_1_E 
# README – PL/SQL Assignment 2

**Student:** Muhirwa Cyusa Brillant  
**Student ID:** 29609  
**Main file:** `29609_muhirwa_cyusa_brillant_assignment2.sql`

## 1. Introduction

This assignment contains SQL and PL/SQL work based on the AUCA staff, student, course, department and enrollment records. I worked through the sections in order, starting with normal SQL queries and then moving to anonymous PL/SQL blocks, conditional statements, loops, cursors and a final comparison between a PL/SQL report and a plain SQL query.

My main approach was to keep each question as a separate block so that I could understand what each part was doing instead of putting all the requirements into one large program.

## 2. Approach Used

### Section A  SQL queries

For Section A, I used ordinary SQL statements.

- In A1(a), I joined `departments` with `employees`, grouped the results by department, and used a subquery to count courses offered by each department.
- In A1(b), I joined departments and employees, calculated the total salary for each department and used `HAVING` to keep only departments whose salary bill was above their budget.

The queries use aggregate functions such as `COUNT`, `SUM`, and `AVG`.

### Section B  Variables and SELECT INTO

For Section B, I used anonymous PL/SQL blocks with declared variables.

- B1 initializes variables for a course, credits and semester start date. It also uses a Boolean value and prints the information with `DBMS_OUTPUT`.
- B2 uses `%TYPE` variables and `SELECT ... INTO` to fetch the details of course 110.
- B3 uses `employees%ROWTYPE` to fetch the complete record for employee 22 and calculates complete years worked.

### Section C  IF statements and calculations

Section C focuses on decision making.

- C1 calculates total potential earnings and uses `IF / ELSIF / ELSE` to classify an employee.
- C2 counts enrollments for course 103 and compares the number with the maximum capacity.
- C3 calculates the age of student 1020 and uses conditions to display an age category and enrollment cohort.

I used `MONTHS_BETWEEN` and `TRUNC` where a whole number of years was required.

### Section D  CASE statements

In Section D, I used both searched CASE and simple CASE logic.

- D1 calculates a grade from the score and compares it with the stored grade.
- D2 uses a simple CASE to assign a building code to the Computer Science department and a searched CASE for the budget status.
- D3 uses a searched CASE to assign a rank number and title based on an employee's job title.

### Section E  Loops and cursor processing

Section E was mainly about repetition.

- E1 uses a loop to process courses starting at course ID 101, calculate tuition from credits, and stop when the total reaches at least 15 credits.
- E2 uses an explicit cursor and a `WHILE` loop to process employees in Computer Science. It calculates the number of employees, salary bill, average salary, high earners, low earners and the highest-paid employee.
- E3 uses a `FOR` loop for students 1001 to 1010. It assigns academic performance and course-load labels and then prints a summary.

### Section F  Combined employee report

F1 combines several techniques into one anonymous block. It fetches employee 5, determines years of service, assigns a pay grade, determines whether a raise condition is met, then compares the employee's salary with other employees in the same department.

I separated the work into profile, salary analysis, department summary and report output so that the logic would be easier to follow.

### Section G  Plain SQL comparison

G1 uses one ordinary SQL query to produce the same main figures calculated in E2. It returns:

- total employees
- total salary bill
- average salary
- high earners
- low earners
- highest salary
- highest-paid employee

This section is useful because it shows that some reporting tasks can be done without a procedural PL/SQL block.

## 3. Testing and Verification

I did not treat the SQL as finished just because the code was written. The important verification step is to run the blocks in an Oracle environment with `SERVEROUTPUT` enabled and compare the results with the requirements.

For my testing, the following checks should be recorded from the actual Oracle run:

1. Run Section A and confirm that the department totals and budget comparison are returned.
2. Run B1 and confirm that all four requested values are printed.
3. Run B2 and check that course ID 110 returns the expected course information.
4. Run B3 and check that employee ID 22 is retrieved and the years worked are displayed.
5. Run C1, C2 and C3 and compare each printed category with the conditions in the question.
6. Run D1 and confirm whether the stored grade agrees with the grade calculated from the score.
7. Run D2 and D3 and check the CASE results against the employee/department data.
8. Run E1 and make sure the loop stops after reaching at least 15 credits.
9. Run E2 and record its six main report figures.
10. Run G1 and compare its figures with E2. The totals, average, high-earner count, low-earner count and highest salary should correspond when both are run against the same database state.

### Important note about verification

The exact output values depend on the Oracle database records at the time the script is executed. Therefore, the final report should use screenshots or copied output from the student's own Oracle run rather than invented numbers.

## 4. Lessons Learned

One of the main things I learned was the difference between SQL and PL/SQL. SQL is useful for retrieving and summarizing data directly, while PL/SQL gives more control when the task needs variables, conditions, loops or procedural calculations.

I also learned how `%TYPE` and `%ROWTYPE` can make PL/SQL variables match database columns and complete table records. This reduces the need to manually repeat data types.

Another useful lesson was understanding cursors. In E2, the cursor allows the program to process employees one by one and keep running totals while checking each salary.

The CASE examples also helped me understand how different conditions can be turned into readable categories such as performance levels, budget status and employee ranks.

## 5. Challenges Faced

A challenge in this assignment was keeping track of many different PL/SQL concepts in separate blocks. It is easy for a variable, condition or `SELECT INTO` statement to be placed incorrectly.

Another challenge is that `SELECT ... INTO` expects the query to return exactly one row. If the required ID does not exist, or if a query returns more than one row, the block can fail.

Loop-based tasks were another area that required attention. For example, E2 has to fetch the first cursor row before entering the `WHILE` loop and then fetch the next row at the end of each iteration.

I also had to be careful with the conditions used for salary and GPA categories because changing an operator such as `>` to `>=` can change the result at a boundary value.

## 6. Conclusion

This assignment gave me practice with both SQL and PL/SQL. I worked with aggregate queries, variables, `%TYPE`, `%ROWTYPE`, `SELECT INTO`, IF statements, CASE expressions, loops, explicit cursors and reporting. The most important part was not only writing the statements, but also checking that the logic produces the expected results when executed against the database.

