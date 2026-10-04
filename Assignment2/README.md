# ASSIGNMENT 2: PL/SQL Fundamentals

**Student:** SEBATWARE Bonny
**ID:** 28321
**Group:** E

---

## 1. Introduction

This assignment covers the basic concepts of **PL/SQL**: variables, %TYPE, %ROWTYPE, DBMS_OUTPUT, IF / ELSIF / ELSE, CASE, loops and cursors, and combining all of them in one program.

It also compares **plain SQL** with **PL/SQL**. 

All queries and blocks were run with the **lecturer** connection in the Oracle SQL Developer extension for VS Code.

> **NB:** The database still contains the changes from Assignment 1, Section E. Engineering salaries were increased by 5% and 5 enrollments were deleted. On a fresh database, some results will be different (for example, the Engineering salary bill in A1 and the enrollment counts in C2 and E3).

---

## 2. Files Included

1. **28321_sebatware_bonny_Assignment2.sql**  all SQL queries and PL/SQL blocks.
2. **28321_sebatware_bonny_Assignment2_Report.pdf**  the approach, code, output screenshot and observation for each question.
3. **README.md** this file.

---

## 3. How to Run the Assignment

### Step 1: Connect to the database

Connect to Oracle with the **lecturer** user. We five tables from Assignment 
1: STUDENTS, COURSES, ENROLLMENTS, EMPLOYEES and DEPARTMENTS.

### Step 2: Open the SQL file

Open 28321_sebatware_bonny_Assignment2.sql.

### Step 3: Run the plain SQL queries (A1 and G1)

Place the cursor inside the query and press **Ctrl + Enter**. The result appears in the **Query Result** tab.

### Step 4: Run the PL/SQL blocks (B1 to F1)

Highlight the whole block, from DECLARE down to the / line, and press **Ctrl + Enter**. The lines printed by DBMS_OUTPUT.PUT_LINE appear in the **Script Output** tab.

If you use the Oracle SQL Developer **desktop** application, run this once first, otherwise nothing is printed:

```sql
SET SERVEROUTPUT ON;
```

---

## 4. Section A: SQL Recap

### A1(a): Department Summary

**Approach**

I started from DEPARTMENTS and used a **LEFT JOIN** to EMPLOYEES, so that departments with no employees are still shown. I used:

**Result**

All 6 departments were returned. Computer Science is first with 16 employees, a salary bill of 1,147,000 and 10 courses. English appears with 0 employees and 0 salary, and Engineering shows 0 courses.

**What I learned**

A LEFT JOIN keeps every row of the main table, even when there is no match in the other table.


### A1(b): Departments Over Budget

**Approach**

I joined DEPARTMENTS and EMPLOYEES, grouped by department name and budget, and used HAVING to keep only the departments whose SUM(salary) is greater than the budget.

**Result**

One department was returned: Computer Science, with a salary bill of 1,147,000 against a budget of 750,000, which is 397,000 over budget.

**What I learned**

WHERE filters individual rows **before** grouping, while HAVING filters groups **after** functions such as SUM() have been calculated.

---

## 5. Section B: Variables, %TYPE, %ROWTYPE and DBMS_OUTPUT

### B1: Declaring and Printing Variables

**Approach**

I declared four variables: a course name, a number of credits, a start date and a BOOLEAN. An IF statement sets the BOOLEAN to TRUE when the credits are 3 or more.

DBMS_OUTPUT.PUT_LINE cannot print a BOOLEAN, so I stored the text 'TRUE' or 'FALSE' in a second variable and printed that instead.

**What I learned**
Not every data type can be printed directly: a BOOLEAN must be converted to text first.

### B2: SELECT INTO with %TYPE

**Approach**

I declared the variables with %TYPE, so each one has the same data type as its column in COURSES. Then I used SELECT ... INTO to read course 110 into the variables. An IF checks whether max_students is 25 or fewer.

**Result**

Machine Learning has 20 seats, so 'Limited Seats Available!' was printed.

**What I learned**

%TYPE keeps the variable in line with the column, so I do not have to type the data type myself. 

### B3: %ROWTYPE and Years Worked

**Approach**

I declared one variable with employees%ROWTYPE, read the whole row of employee 22 with SELECT * INTO, and then used single fields such as v_emp.first_name, v_emp.salary and v_emp.hire_date. I used EXTRACT(YEAR ...) on the hire date and on today's date to calculate the years worked.

**What I learned**

%ROWTYPE is useful when I need many columns from one row, because I do not have to create a separate variable for each column.

---

## 6. Section C: IF / ELSIF / ELSE Conditions

### C1: Employee Commission Checker

**Approach**

I read the name, salary and commission of employee 1 (John Manager) with SELECT INTO. Then I used an IF / ELSIF / ELSE structure with the four conditions in the same order as the question. Only the first true condition runs.

The status variable must be long enough for the longest message,I declared it as VARCHAR2(100). The potential earnings use NVL(commission_pct, 0) so that a NULL commission counts as zero.

**Result**

John Manager has a commission and a salary above 80,000, so the status is 'High-value manager with commission', and his total potential earnings are 89,250.

**What I learned**

 A VARCHAR2 variable that is too short for its text causes the error ORA-06502.

### C2: Course Availability Check

**Approach**

First, I ran a normal SQL query to see how many students are enrolled in each course, so I knew what result to expect. Then I counted the enrollments for course 103 inside the block and compared the number with 50% and 80% of the maximum capacity and with the full capacity, using IF / ELSIF / ELSE.

**Result**

PL/SQL Programming has 9 students out of 25, which is below 50%, so the status is 'Open, Plenty of Seats available'.

**What I learned**

 Checking the expected value with plain SQL first makes it easy to confirm that the block is correct.

### C3: Student Age Check

**Approach**

I calculated the age of student 1020 with:

```sql
TRUNC(MONTHS_BETWEEN(SYSDATE, date_of_birth) / 12)
```


**Result**

Tom Clark is 22 ('Traditional student age') and joined in 2024.

**What I learned**

Trunc reduce the result of a number into a proper easy number that one can read.


---

## 7. Section D: CASE Statements and Expressions

### D1: Score to Grade Conversion

**Approach**

I read the score and stored grade of enrollment 5 and used a **searched CASE** to convert the score.

**Result**

The score is 80, the computed grade is B, and it matches the stored grade ('Grade match: YES').

**What I learned**

A searched CASE is a clear way to write many ranges. Like IF, it stops at the first true condition, so the ranges are written from the highest down.

### D2: Department Building Codes

**Approach**

I used a **simple CASE** on department_name to choose the building code, and a **CASE expression** inside DBMS_OUTPUT.PUT_LINE to print the budget status.

**Result**

Computer Science gets 'BLD-CS | ICT Wing' and is Well Funded (budget 750,000).

**What I learned**

 A CASE *statement* ends with `END CASE;`, but a CASE *expression* used inside PUT_LINE ends with END only.

### D3: Job Title Rank

**Approach**

I read employee 14 and used a searched CASE on the job title to set both the rank number and the rank title. 

**Result**

Nina Professor is an Assistant Professor (Rank 3), so she is not eligible for promotion yet.

**What I learned**

CASE can be combined with IF to apply business rules, and LIKE finds part of a text value.

---

## 8. Section E: Loops

### E1: Basic LOOP – Tuition Fee Calculator

**Approach**

Starting from course 101, each pass of the basic `LOOP`:

1. Reads the course name and credits.
2. Adds the credits to the running total.
3. Adds the tuition (credits × 150,000) to the running total.
4. Prints the course with the running totals.
5. Exits when the total credits reach 15 or more.

```sql
EXIT WHEN v_total_credits >= 15;
```

**Result**

Five courses were added, for 17 credits and RWF 2,550,000, which is an average of RWF 150,000 per credit.

**What I learned**

A basic LOOP repeats until an EXIT WHEN condition is true. Without that line, the loop would run forever.

### E2: WHILE Loop – Computer Science Salary Report

**Approach**

I declared an **explicit cursor** for the Computer Science employees. The cursor is opened and the first row is fetched **before** the WHILE loop. 


The loop continues while select_emp_cs%FOUND is true, and the cursor is closed at the end.

**Result**

16 employees, RWF 1,147,000 total, RWF 71,687.50 average, 5 high earners, 4 low earners, and Amy Professor as the highest paid with RWF 102,000. These totals match the Computer Science row of A1(a).

**What I learned**

I learned that before closing the loop we must fetch again and if we don't do so then the cursor will remain on the the first row.

### E3: FOR Loop – Academic Performance Table

**Approach**

A numeric FOR loop goes through student IDs **1001 to 1010**. For each student I:

1. Read the name and GPA.
2. Count the enrollments.
3. Use a CASE to assign the GPA label, and increase that label's counter.
4. Use a second CASE to assign the course-load label.
5. Print one row.


**Result**

10 students were printed: 1 Summa Cum Laude, 2 Magna Cum Laude, 2 Cum Laude, 3 Satisfactory and 2 Probation.

**What I learned**

1. A numeric FOR loop controls its own counter.  
2. Exception handling inside the loop stops one missing record from ending the whole process.

---

## 9. Section F: Combined Challenge

### F1: Employee Profile Report

**Approach**

This block combines everything from Sections B to E, in four steps.

* **Step 1  Profile:** read employee 5 with employees%ROWTYPE, calculate the years of service with MONTHS_BETWEEN(SYSDATE, hire_date) / 12, and classify them as Probationary, Confirmed or Senior Staff with IF / ELSIF / ELSE.

* **Step 2 Salary analysis:** assign a pay grade with a CASE, using  ranges.

* **Step 3  Department summary:** a cursor FOR loop goes through all employees of the same department to count colleagues (excluding the selected employee), find the highest salary, and count colleagues who earn more.
* **Step 4 Report:** print the full profile with DBMS_OUTPUT.PUT_LINE, using TO_CHAR for thousands separators.

**Result**

Tom Engineer has 7.1 years of service (Senior Staff) and earns RWF 80,000 (Pay Grade 3). A raise is recommended, to RWF 88,000. He has 15 colleagues, the highest salary in the department is RWF 102,000, and 2 colleagues earn more than him.

**What I learned**

 Writing it in separate, commented steps made it possible to check each part on its own.

---

## 10. Section G: Plain SQL Equivalent

### G1: SQL Equivalent of E2

**Approach**

I wrote one SQL query on the Computer Science employees using COUNT(), SUM(), AVG() and MAX(). SUM(CASE WHEN ... THEN 1 ELSE 0 END)` counts the high and low earners, and the line below returns the name that goes with the highest salary:

```sql
MAX(first_name || ' ' || last_name) KEEP (DENSE_RANK LAST ORDER BY salary)
```

**Result**

The query returned exactly the same figures as E2.

**What I learned**

SQL can calculate totals, averages and counts for a whole group at once, without processing each employee one by one.

---

## 11. SQL vs PL/SQL

For this salary report I would use **plain SQL**:

* It gives the same result in one short statement , while the E2 block needs more than 60 lines with a cursor, counters and IF statements.
* Shorter code is easier to read, check and fix.
* The database is designed to process whole sets of rows at once, so one SQL query is usually faster than a loop that handles one row at a time, especially on large tables.

I would use **PL/SQL** when each row needs its own logic or action, for example updating records one by one, calling procedures, or producing a step-by-step report like F1.

---

## 12. Overall Challenges


1. A CASE statement assigns a value and ends with END CASE, while a CASE expression used inside an output statement ends with END. It confused me and I need to consult other sources for debugging.

2.  Some numbers differ from the original data (for example, Engineering's salary bill is 438,900 instead of 418,000), so I checked every result against the current data.

3. Making PL/SQL results match SQL results. E2 and G1 helped confirm that the loop calculations give the same answer as SQL aggregate functions.

---

## END
---
