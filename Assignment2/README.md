# PLSQL_2026_2027_1_E 
Names:ISIMBI Kabera Ghislaine
ID:28036

# INTRODUCTION

These queries were written in Visual Studio Code and tested using oracle SQL Developer. the queries are organized into sections A,B,C,D,E F and G. The following is the approach , the lessons and the challenges i faced on each section(task).

# Section A 

## A1(a) - Department Summary

### Approach Used

I used the `DEPARTMENTS` table as the main table and used a `LEFT JOIN` with the `EMPLOYEES` table. This allowed me to include all departments, even departments that do not have employees.

I used `COUNT()` to count employees, `SUM()` to calculate the total salary bill, and `AVG()` with `ROUND()` to calculate the average salary to two decimal places. I also used `NVL()` so that departments without employees would display zero instead of NULL.

For the number of courses, I used a correlated subquery on the `COURSES` table. The subquery counts courses whose department matches the department currently being processed.


## A1(b) - Departments Over Budget

### Approach Used

For this task, I joined the `DEPARTMENTS` and `EMPLOYEES` tables using the department name. I used `SUM()` to calculate the total salary bill for each department and subtracted the department budget from the salary bill to calculate the amount over budget.

I used `GROUP BY` to calculate the results separately for each department and `HAVING` to display only departments where the total salary bill was greater than the department budget.

## Lessons Learned in Section A

From Section A, I learned how to use `LEFT JOIN`, aggregate functions, `GROUP BY`, `HAVING`, and correlated subqueries. I also learned why related tables containing multiple records should be handled carefully when calculating counts and totals.

## Challenges Faced in section A

One challenge was understanding why a direct join between employees and courses could produce incorrect totals.

# Section B 

## B1 - Variables and DBMS_OUTPUT

### Approach Used 

I created 4 variables for the course name, number of credits, semester start date and heavy-course status. I initialized the variables with the required values and used an IF statement to determine whether the course had three or more credits and also i used DBMS_OUTPUT.PUT_LINE to display the results. 

## B2 - SELECT INTO and %TYPE

### Approach Used 

I declared variables using %TYPE so that their datatypes matched the corresponding columns in the COURSES table. I also used SELECT INTO to get the course name, instructor, credits and maximum number of students for course_id 110.

## B3 - %ROWTYPE

### Approach Used

I declared an employees%ROWTYPE variable so that it could store the complete row for employee_id 22. I used SELECT INTO to fetch the employee record and accessed individual columns through the row variable.

I used EXTRACT(YEAR FROM hire_date) to obtain the employee's hire year. I then used MONTHS_BETWEEN, division by 12 and TRUNC to calculate the employee's complete years of service.

## Lessons Learned in section B

I learned how to declare and initialize PL/SQL variables and how to display their values using DBMS_OUTPUT.PUT_LINE. I also learned the difference between %TYPE and %ROWTYPE.

## Challenges Faced in section B

One challenge was understanding how %TYPE and %ROWTYPE are different. I also had to remember that BOOLEAN values cannot be printed directly using DBMS_OUTPUT.PUT_LINE, so I used an IF statement to display the Boolean result as text.

# Section C 

## C1 - Employee Commission Checker

### Approach Used

I retrieved employee_id 1 from the EMPLOYEES table using SELECT INTO and variables declared with %TYPE. I used an IF/ELSIF/ELSE structure to classify the employee according to the commission status and salary amount. NVL() was used so that a NULL commission would be treated as zero.

## C2 - Course Availability Check

### Approach Used

I retrieved course_id 103 from the COURSES table and used a separate SELECT COUNT(*) statement to determine the number of students currently enrolled in the course.Then i used IF/ELSIF conditions to compare the current enrollment with 50% and 80% of the course's maximum capacity. 

## C3 - Student Age Check

### Approach Used

I retrieved student_id 1020 from the STUDENTS table and calculated the student's age in complete years using TRUNC(MONTHS_BETWEEN(SYSDATE, date_of_birth) / 12).

I used IF/ELSIF/ELSE to classify the student according to the required age ranges. A separate IF statement was used to check whether the student's enrollment year was 2023.

## Lessons Learned in section C 

I learned how IF, ELSIF and ELSE can be used to make decisions in PL/SQL based on database values. I also learned how multiple conditions can be combined using AND and how NVL() can be used when a database value may be NULL.

## Challenges Faced in section C

One challenge was making sure that the conditions were written in the correct order so that only the right message was displayed. I also had to carefully apply the 50% and 80% enrollment and calculate the student's age using the exact formula required by the lecturer.

# Section D 

## D1 - Score to Grade Conversion

### Approach Used

I retrieved the score and stored grade for enrollment_id 5 using SELECT INTO and variables declared with %TYPE. I used a searched CASE statement to convert the score into the required letter grade, including a separate condition for a NULL score.

## D2 - Department Building Codes

### Approach Used

I retrieved the Computer Science department name and budget from the DEPARTMENTS table. I used a simple CASE statement to assign the required building code based on the department name.

I then used a CASE expression to classify the department's budget as Well Funded, Adequately Funded or Underfunded.

## D3 - Job Title Rank

### Approach Used

I retrieved employee_id 14 and used a searched CASE statement to assign a rank number and rank title based on the employee's job title. The CASE statement also checks whether the title contains Developer, Engineer, Admin or Coordinator.

Finally, I used an IF statement to determine whether the employee was eligible for promotion based on the rank and salary conditions.

## Lessons Learned in section D

I learned the difference between simple CASE and searched CASE statements in PL/SQL. I also learned how CASE can be used to assign values based on different conditions and how CASE expressions can be used inside variable assignments.

## Challenges Faced in section D

One challenge was understanding when to use a simple CASE and when to use a searched CASE. I also had to make sure that the conditions were arranged correctly, especially when checking job titles containing specific words.

# Section E 

## E1 - Basic LOOP: Tuition Fee Calculator

### Approach used 

I used a basic LOOP to process courses starting from course_id 101. For each iteration, I called the course name and credits, added the credits to a running total and calculated the tuition using RWF 150,000 per credit.

The loop uses EXIT WHEN to stop when the total number of credits reaches 15 or more. After the loop, the final credits, total tuition and average cost per credit are displayed.

## E2 - WHILE Loop: Department Salary Report

### Approach used

I used an explicit cursor to retrieve employees from the Computer Science department and processed the records using a WHILE loop.

For every employee, I added the salary to the total salary bill, counted high earners and low earners and tracked the highest-paid employee.

## E3 - FOR Loop: Academic Performance Table

### Approach used

I used a numeric FOR loop to process student IDs from 1001 to 1010. For each student, I retrieved the name and GPA and counted the student's enrollments.

I used a CASE statement to assign a performance label based on GPA and another CASE statement to classify the student's course load. I also counted the number of students in each performance category.

## Lessons Learned in section E

I learned how the three main PL/SQL loop types work. A basic LOOP requires an EXIT condition, a WHILE loop continues while a condition is true, and a FOR loop automatically manages the loop counter.

I also learned how loops can be combined with SELECT statements, cursors, IF statements and CASE expressions to process multiple database records.

## Challenges Faced in section E

The main challenge was understanding how to control the loop correctly and avoid processing too many or too few records.

## Section F

### F1. Employee Profile Report

### Approach Used

First, I used `%ROWTYPE` to fetch the complete employee record into one variable. I then calculated the employee's years of service using `MONTHS_BETWEEN()`.I used `IF / ELSIF / ELSE` to classify the employee according to his years of service as Probationary, Confirmed, or Senior Staff.

For the salary analysis, I used a searched `CASE` statement to assign
the employee a pay grade from 1 to 5 based on salary ranges. I also used an IF statement to determine whether a salary raise was recommended.

Finally, I used a `FOR` loop to process all employees in Tom's
department. The loop counted his colleagues, found the highest salary
in the department, and counted colleagues earning more than Tom.

### lesson Learned in section F

- `%ROWTYPE`
- `MONTHS_BETWEEN()`
- `IF / ELSIF / ELSE`
- `CASE`
- `FOR LOOP`
- `DBMS_OUTPUT.PUT_LINE`
- `TO_CHAR()` for salary formatting

### Challenge Faced in section F

One challenge was combining several PL/SQL concepts into one block while keeping the calculations and output organized. I solved
this by dividing the block into four steps: profile, salary analysis,
department summary, and final report.

## Section G 

### G1 Computer Science Salary Report

### Approach Used

The query uses aggregate functions such as COUNT, SUM, AVG, and MAX
to calculate the number of employees, total salary bill, average salary,and highest salary.Also CASE condition was used to count high earners(above 75,000) and low earners (below 65,000).

### Lesson Learned in section G

This section helped me understand that the same database information
can be obtained using either SQL aggregate functions or PL/SQL
procedural logic. SQL is more direct for producing simple summary
reports.

### Challenges Faced in section G

The main challenge was making sure the SQL query produced the same
results as the E2 PL/SQL report.