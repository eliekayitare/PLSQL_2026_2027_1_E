# PLSQL_2026_2027_1_E 
Names:ISIMBI Kabera Ghislaine
ID:28036

# INTRODUCTION

These queries were written in Visual Studio Code and tested using oracle SQL Developer. the queries are organized into sections A,B,C,D,E and F. The following are the steps explain how to run each section.

# Section A 

## A1(a) - Department Summary

### Approach

I used the `DEPARTMENTS` table as the main table and used a `LEFT JOIN` with the `EMPLOYEES` table. This allowed me to include all departments, even departments that do not have employees.

I used `COUNT()` to count employees, `SUM()` to calculate the total salary bill, and `AVG()` with `ROUND()` to calculate the average salary to two decimal places. I also used `NVL()` so that departments without employees would display zero instead of NULL.

For the number of courses, I used a correlated subquery on the `COURSES` table. The subquery counts courses whose department matches the department currently being processed.

### Testing and Observation

I ran the query in Oracle SQL Developer using the lecturer's database schema. The query executed successfully and returned the department summary with the required employee and course information.

I checked the results to make sure that all departments were included and that the salary totals and course counts were displayed correctly.


## A1(b) - Departments Over Budget

### Approach

For this task, I joined the `DEPARTMENTS` and `EMPLOYEES` tables using the department name. I used `SUM()` to calculate the total salary bill for each department and subtracted the department budget from the salary bill to calculate the amount over budget.

I used `GROUP BY` to calculate the results separately for each department and `HAVING` to display only departments where the total salary bill was greater than the department budget.

### Testing and Observation

I ran the query in Oracle SQL Developer and checked the returned departments. The query displayed only departments whose total salary bill was greater than their allocated budget.

## Lessons Learned

From Section A, I learned how to use `LEFT JOIN`, aggregate functions, `GROUP BY`, `HAVING`, and correlated subqueries. I also learned why related tables containing multiple records should be handled carefully when calculating counts and totals.

## Challenges Faced

One challenge was understanding why a direct join between employees and courses could produce incorrect totals.

# Section B 

## B1 - Variables and DBMS_OUTPUT

### Approach

I created 4 variables for the course name, number of credits, semester start date and heavy-course status. I initialized the variables with the required values and used an IF statement to determine whether the course had three or more credits and also i used DBMS_OUTPUT.PUT_LINE to display the results. 

### Testing and Observation

I tested the block in Oracle SQL Developer with SERVEROUTPUT enabled. The block executed successfully and displayed the course name, credits, semester start date and heavy-course status.

## B2 - SELECT INTO and %TYPE

### Approach

I declared variables using %TYPE so that their datatypes matched the corresponding columns in the COURSES table. I also used SELECT INTO to get the course name, instructor, credits and maximum number of students for course_id 110.

### Testing and Observation

I tested the block in Oracle SQL Developer and verified that the information returned was for course_id 110. The values displayed came directly from the COURSES table.


## B3 - %ROWTYPE

### Approach

I declared an employees%ROWTYPE variable so that it could store the complete row for employee_id 22. I used SELECT INTO to fetch the employee record and accessed individual columns through the row variable.

I used EXTRACT(YEAR FROM hire_date) to obtain the employee's hire year. I then used MONTHS_BETWEEN, division by 12 and TRUNC to calculate the employee's complete years of service.

### Testing and Observation

I tested the block in Oracle SQL Developer and verified the employee's name, department, salary and hire year. 

## Lessons Learned from Section B

I learned how to declare and initialize PL/SQL variables and how to display their values using DBMS_OUTPUT.PUT_LINE. I also learned the difference between %TYPE and %ROWTYPE and how SELECT INTO is used to retrieve database values into variables.

## Challenges Faced

One challenge was understanding how %TYPE and %ROWTYPE are different. I also had to remember that BOOLEAN values cannot be printed directly using DBMS_OUTPUT.PUT_LINE, so I used an IF statement to display the Boolean result as text.

# Section C 

## C1 - Employee Commission Checker

### Approach

I retrieved employee_id 1 from the EMPLOYEES table using SELECT INTO and variables declared with %TYPE. I used an IF/ELSIF/ELSE structure to classify the employee according to the commission status and salary amount. NVL() was used so that a NULL commission would be treated as zero.

### Testing and Observation

The IF/ELSIF/ELSE structure selected one profile message according to the employee's actual database values.The block also displayed the employee's total potential earnings.

## C2 - Course Availability Check

### Approach

I retrieved course_id 103 from the COURSES table and used a separate SELECT COUNT(*) statement to determine the number of students currently enrolled in the course.Then i used IF/ELSIF conditions to compare the current enrollment with 50% and 80% of the course's maximum capacity. 

### Testing and Observation

The availability status was determined from the actual enrollment count and maximum capacity in the database.

## C3 - Student Age Check

### Approach

I retrieved student_id 1020 from the STUDENTS table and calculated the student's age in complete years using TRUNC(MONTHS_BETWEEN(SYSDATE, date_of_birth) / 12).

I used IF/ELSIF/ELSE to classify the student according to the required age ranges. A separate IF statement was used to check whether the student's enrollment year was 2023.

### Testing and Observation

The appropriate age classification and enrollment-year message were displayed based on the student's actual database information.

## Lessons Learned from Section C

I learned how IF, ELSIF and ELSE can be used to make decisions in PL/SQL based on database values. I also learned how multiple conditions can be combined using AND and how NVL() can be used when a database value may be NULL.

## Challenges Faced

One challenge was making sure that the conditions were written in the correct order so that only the appropriate message was displayed. I also had to carefully apply the 50% and 80% enrollment thresholds and calculate the student's age using the exact formula required by the lecturer.
