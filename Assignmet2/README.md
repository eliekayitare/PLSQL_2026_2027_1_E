# INSY 8311-Database Development with PL/SQL
## Assignment 2: PL/SQL Fundamentals
Student Name: KAJIBWAMI BARAKA Joel
Student ID:26091
Course: INSY 8311-Database Development with PL/SQL
Database: Oracle Database XE-XEPDB1
Assignment: Assignment 2-PL/SQL Fundamentals
Branch: 26

## 1. Introduction
The purpose of the assignment was to move from basic SQL operations into fundamental PL/SQL programming concepts. The assignment required me to work with anonymous PL/SQL blocks, variables, %TYPE, %ROWTYPE, SELECT INTO, conditional statements, CASE statements, and different types of loops.
The work was completed using the existing Oracle database schema in the XEPDB1 database. The schema contains the following main tables:
* STUDENTS
* COURSES
* ENROLLMENTS
* EMPLOYEES
* DEPARTMENTS
The assignment also required plain SQL queries in Sections A and G, while the main programming tasks in Sections B to F were implemented using PL/SQL and DBMS_OUTPUT.PUT_LINE.

## 2. Objectives
The main objectives of this assignment were to:
1. Review important SQL concepts using the existing database schema.
2. Create and execute anonymous PL/SQL blocks.
3. Declare and initialize PL/SQL variables.
4. Use %TYPE to declare variables based on table column datatypes.
5. Use %ROWTYPE to retrieve and work with complete database rows.
6. Use SELECT INTO to retrieve database values into PL/SQL variables.
7. Display results using DBMS_OUTPUT.PUT_LINE.
8. Implement IF, ELSIF, and ELSE conditions.
9. Implement simple and searched CASE statements.
10. Use basic LOOP, WHILE, and numeric FOR loops.
11. Combine several PL/SQL concepts in one anonymous block.
12. Compare PL/SQL results with equivalent SQL results.
13. Practice testing, debugging, documenting, and committing database work using Git.

# 3. Assignment Implementation
## Section A-SQL Recap
Section A was used to review SQL before moving into PL/SQL.

### A1(a)-Department Summary
I created a query that retrieves the department name, location, number of employees, total salary bill, average salary, and number of courses offered by each department.
The employee information was obtained using a LEFT JOIN, while the number of courses was obtained using a correlated subquery.
The use of LEFT JOINensures that departments without employees can still appear in the result.
I also used:
* COUNT() to count employees.
* SUM() to calculate the total salary bill.
* AVG() to calculate average salary.
* ROUND() to round the average salary.
* NVL() to display zero instead of NULL.
* ORDER BY to arrange departments according to total salary bill.
The result of this query was later used to verify the Computer Science salary calculations in Task E2.

### A1(b)-Departments Over Budget
For this task, I used GROUP BY and HAVING to identify departments where the total employee salary bill is greater than the department budget.
The query calculates:
* Department name
* Budget
* Total salary bill
* Amount over budget
### Important Observation
I learned that joining both EMPLOYEES and COURSES directly to DEPARTMENTS can produce incorrect counts because both tables can contain multiple records for the same department.
For example, if one department has multiple employees and multiple courses, joining the two tables can multiply rows and cause salary totals and employee counts to be repeated.
For this reason, the assignment required the employee LEFT JOIN and a separate correlated subquery for the course count.

# 4. Section B-Variables, `%TYPE`, `%ROWTYPE` and DBMS_OUTPUT
## B1-Variables and DBMS_OUTPUT
In B1, I declared four variables:
* VARCHAR2(100) for a course name
* NUMBER(1) for credits
* DATE for the semester start date
* BOOLEAN for determining whether the course is considered a heavy course
The Boolean value was converted into text before being displayed because DBMS_OUTPUT.PUT_LINE cannot directly print a Boolean value.
### Observation
The block successfully demonstrated how PL/SQL variables can be declared, initialized, processed using a condition, and displayed using DBMS_OUTPUT.PUT_LINE.

## B2-SELECT INTO and `%TYPE`
In B2, I retrieved the information for course ID 110.
The variables were declared using %TYPE, for example:
```sql
v_course_name courses.course_name%TYPE;
```
This allows the variable to use the same datatype as the corresponding table column.
I used SELECT INTO to retrieve:
* Course name
* Instructor
* Credits
* Maximum number of students
I also added a condition to display Limited seats available! when the course capacity was 25 or fewer.
### Observation

This task helped me understand how SELECT INTO transfers values from a database query into PL/SQL variables.

## B3–`%ROWTYPE`
In B3, I used:
```sql
employees%ROWTYPE
```
to retrieve the complete employee record for employee ID 22.
Instead of declaring a separate variable for every column, %ROWTYPE created a record containing the structure of an entire row from the EMPLOYEES table.
I then accessed individual values using expressions such as:
```sql
v_employee.first_name
v_employee.last_name
v_employee.salary
v_employee.hire_date
```
I also used EXTRACT(YEAR FROM hire_date) to obtain the employee's hire year and MONTHS_BETWEEN() to calculate the complete years of service.
### Observation
The main lesson from this task was the difference between %TYPE and %ROWTYPE. %TYPE is useful when a variable represents one column, while %ROWTYPE is useful when working with an entire database row.

# 5. Section C-IF / ELSIF / ELSE
## C1-Employee Commission Checker
For C1, I retrieved employee ID 1 and evaluated the employee's salary and commission percentage.
The program uses IF, ELSIF, and ELSE to select exactly one employee classification.
I also calculated potential earnings using:
```sql
salary + (salary * NVL(commission_pct, 0))
```
### Observation
I learned how multiple conditions can be evaluated sequentially using IF/ELSIF/ELSE.
I also learned why NVL() is important when performing calculations involving values that may be NULL.

## C2-Course Availability Check
For C2, I retrieved course ID 103 and counted the students enrolled in the course.
The current enrollment was compared with the course capacity using different thresholds.
The program therefore identifies whether the course is:
* Open
* Filling up
* Almost full
* Full
### Observation
This task demonstrated how database values can be retrieved and then used in business rules inside PL/SQL.

## C3-Student Age Check
For C3, I retrieved student ID 1020.
The student's age was calculated using:
```sql
TRUNC(MONTHS_BETWEEN(SYSDATE, date_of_birth) / 12)
```
The program then classified the student according to age.
A separate condition was used to determine whether the student joined the university in 2023.
### Observation
This task helped me practice date calculations in Oracle and using the calculated value inside conditional logic.

# 6. Section D-CASE Statements and Expressions
## D1-Score to Grade Conversion
In D1, I retrieved the score and stored grade for enrollment ID 5.
A searched CASE statement was used to convert the score into a letter grade.
The calculated grade was then compared with the grade stored in the database.
The program displays either:
```text
Grade match: YES
```
or a message showing the stored and computed grades when they do not match.
### Observation
This task showed me how CASE can be used as an alternative to a long series of conditional statements.

## D2-Department Building Codes
For D2, I retrieved the Computer Science department.
A simple CASE statement was used to assign a building code according to the department name.
A second CASE expression classified the department budget as:
* Well Funded
* Adequately Funded
* Underfunded
### Observation
I learned the difference between a simple CASE and a searched CASE.
A simple CASE compares one expression against possible values, while a searched CASE evaluates conditions.

## D3-Job Title Rank
For D3, I retrieved employee ID 14.
The employee's job title was evaluated using a searched CASE statement to assign:
* Rank number
* Rank title
The program then used an IF statement to determine the employee's promotion eligibility according to the conditions specified in the assignment.
### Observation
This task demonstrated how CASE and IF can be combined within the same PL/SQL block to implement multiple business rules.

# 7. Section E-Loops
## E1-Basic LOOP: Tuition Fee Calculator
For E1, I used a basic PL/SQL loop.
The program starts from course ID 101 and processes courses in course ID order.
For every course, it:
1. Retrieves the course name and credits.
2. Adds the credits to the running total.
3. Calculates the tuition using RWF 150,000 per credit.
4. Displays the current total.
5. Stops when the total reaches at least 15 credits.
The loop uses:
```sql
LOOP
...
EXIT WHEN ...
...
END LOOP;
```
### Observation
The important concept learned from this task was how a basic loop can repeatedly execute a block of code until a specified exit condition is reached.

## E3-FOR Loop: Academic Performance Table
For E3, I used a numeric FOR loop to process student IDs from:
```text
1001 to 1010
```
For each student, I retrieved:
* Student name
* GPA
* Number of enrollments
Two CASE expressions were then used:
1. To classify academic performance.
2. To classify course load.
At the end of the loop, the program reports the total number of students processed and the number of students in each performance category.
### Observation
This task helped me understand the difference between a numeric FOR loop and the other loop types.
A numeric FOR loop automatically manages the loop counter, making it convenient when processing a known numeric range.

# 8. Section F-Combined Challenge
## F1-Employee Profile Report
F1 combines several concepts from the previous sections into one anonymous PL/SQL block.
The employee analyzed is employee ID 5.
### Step 1-Profile
I used %ROWTYPE to retrieve the employee's complete record.
The years of service were calculated using:
```sql
MONTHS_BETWEEN(SYSDATE, hire_date) / 12
```
The employee was then classified using IF/ELSIF/ELSE.
### Step 2-Salary Analysis
I designed salary ranges for five pay grades and implemented them using a CASE expression.
The program also checks whether the employee meets the conditions for a recommended salary increase.
When the conditions are satisfied, the proposed salary is calculated as:
```sql
current_salary * 1.10
```
### Step 3-Department Summary
A FOR loop was used to process employees in the same department.
The program calculates:
* Number of colleagues
* Highest salary in the department
* Number of colleagues earning more than the selected employee
The selected employee is excluded from the colleague count.
### Step 4-Report
Finally, the program displays all calculated information in the report layout required by the assignment.
### Observation
This was the most comprehensive task because it required several PL/SQL concepts to work together in one program.

# 9. Testing and Verification
I tested each SQL query and PL/SQL block separately in Oracle SQL Developer.
Before testing the PL/SQL blocks, I enabled:
```sql
SET SERVEROUTPUT ON;
```
For each task, I checked:
1. Whether the code compiled successfully.
2. Whether the required database records were retrieved.
3. Whether the expected calculations were performed.
4. Whether the required conditions were executed correctly.
5. Whether DBMS_OUTPUT.PUT_LINE displayed the expected information.
6. Whether the output matched the requirements in the assignment.
7. Whether related tasks produced consistent results.

# 10. Lessons Learned
This assignment improved my understanding of the relationship between SQL and PL/SQL.
The major lessons I learned were:
1. SQL is mainly used to retrieve and manipulate data, while PL/SQL allows procedural programming around SQL.
2. %TYPE helps create variables whose datatype follows the database column.
3. %ROWTYPE allows an entire database row to be stored in a PL/SQL record.
4. SELECT INTO is useful for retrieving query results into PL/SQL variables.
5. DBMS_OUTPUT.PUT_LINE can be used to display PL/SQL results during testing.
6. IF/ELSIF/ELSE is useful for implementing conditional business rules.
7. CASE provides another way of implementing conditional logic.
8. Basic, WHILE, and FOR loops provide different mechanisms for repeated processing.
9. Cursors allow PL/SQL to process multiple database records sequentially.
10. SQL results can be used to verify calculations performed by PL/SQL.
11. Proper testing is important because PL/SQL blocks can compile but still produce unexpected results if the logic is incorrect.
12. Comments and structured code make PL/SQL programs easier to understand and maintain.

# 11. Project Structure
```text
Assignment2/
26091_Kajibwami_Baraka_Joel_assignment2.sql
26091_Kajibwami_Baraka_Joel_assignment2.pdf
README.md
```
### SQL File
Contains all SQL and PL/SQL solutions for Sections A-F.
### PDF Report
Contains:
* SQL queries
* PL/SQL blocks
* Output screenshots
* Testing evidence
* Observations
### README
Contains:
* Project overview
* Objectives
* Implementation approach
* Testing approach
* Lessons learned

# 12. Conclusion
This assignment provided practical experience with the fundamental features of Oracle PL/SQL.
Starting with SQL recap queries, I progressed to anonymous PL/SQL blocks, variables, %TYPE, %ROWTYPE, SELECT INTO, conditional statements, CASE expressions, loops, cursors, and combined procedural logic.
The assignment also helped me understand how to verify PL/SQL calculations using ordinary SQL and how to document database programming work systematically.
Overall, the implementation gave me practical experience in writing, testing, debugging, and documenting PL/SQL programs against the existing Oracle XEPDB1 database schema.

## Author
Name: KAJIBWAMI BARAKA Joel
Student ID: 26091
Course: INSY 8311-Database Development with PL/SQL
Assignment: Assignment 2-PL/SQL Fundamentals
Academic Year: 2025-2026
