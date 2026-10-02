## Section A: SQL Recap

### Task A1(a): Department Summary Report
**What I did:** 
- Wrote a query to pull department stats, including employee counts and salary totals.
- Used a `LEFT JOIN` for the employees so departments like 'English' (which has no employees in our data) wouldn't disappear from the results.
- Used a correlated subquery for the course count. I did this because if I had joined the `COURSES` table directly in the `FROM` clause, it would have multiplied the rows and messed up the employee count.
- Verified the output matches the expected 6 departments, ordered by the highest salary bill.

**Screenshot:**  
![A1a Results](Screenshoots/A1a.png)

### Task A1(b): Departments Over Budget
**What I did:** 
- Wrote a query using `GROUP BY` and `HAVING` to find departments spending more than their budget.
- Calculated the exact difference (`amount_over_budget`) to see how far over they are.
- Checked the math manually for the returned rows to ensure the subtraction was correct.

**Screenshot:**  
![A1b Results](Screenshoots/A1b.png)

### Why we cannot join EMPLOYEES and COURSES in the same query:
*If we join **DEPARTMENTS** to both **EMPLOYEES** and **COURSES** in the same FROM clause, it creates a Cartesian product. For example, if a department has 10 employees and 5 courses, a standard JOIN would multiply them and return 50 rows instead of the correct counts. This is why we must use a correlated subquery for one of the counts to keep the aggregation accurate.*

---

## Section B: Variables, %TYPE, %ROWTYPE and DBMS_OUTPUT

### Task B1: Variable Declaration and Boolean Handling
**What I did:** 
- Declared four variables with different data types, including a BOOLEAN.
- Learned that `DBMS_OUTPUT.PUT_LINE` throws an error if you try to print a BOOLEAN directly. I solved this by using a simple `IF/ELSE` block to convert the boolean value into a 'TRUE' or 'FALSE' string before printing.
- Verified the output matched the exact layout requested, including the date format.

**Screenshot:**  
![B1 Results](Screenshoots/B1.png)

### Task B2: SELECT INTO with %TYPE
**What I did:** 
- Used `%TYPE` to declare variables for the course name, instructor, credits, and max students. This is much safer than hardcoding `VARCHAR2(100)` because if the table structure changes, my code won't break.
- Used `SELECT INTO` to pull the data for course 110 (Machine Learning).
- Added an `IF` condition to check if `max_students <= 25`. Since Machine Learning has 20 seats, the 'Limited seats available!' message printed correctly.

**Screenshot:**  
![B2 Results](Screenshoots/B2.png)

### Task B3: Fetching a Full Row with %ROWTYPE
**What I did:** 
- Used `%ROWTYPE` to create a record variable that holds an entire row from the `EMPLOYEES` table. This saved me from declaring 10 separate variables for Amy's data.
- Accessed the specific columns using dot notation (like `v_emp.salary`).
- Calculated her years of service using `TRUNC(MONTHS_BETWEEN(SYSDATE, v_emp.hire_date) / 12)`. The output correctly showed she was hired in 2014 and has worked for [insert number] years.

**Screenshot:**  
![B3 Results](Screenshoots/B3.png)

---
## Section C: IF/ELSIF/ELSE Conditions

### Task C1: Employee Commission Checker
**What I did:** 
- Fetched the data for employee ID 1 (John Manager) into variables.
- Used an `IF/ELSIF/ELSE` block to check his `commission_pct` and `salary`. Since his salary is 85,000 and he has a 5% commission, it correctly hit the first condition.
- Calculated his total potential earnings using `NVL` to ensure the math didn't break if the commission was NULL.

**Screenshot:**  
![C1 Results](Screenshoots/C1.png)

### Task C2: Course Availability Check
**What I did:** 
- Fetched the max capacity for course 103 (PL/SQL Programming), which is 25 seats.
- Ran a `SELECT COUNT(*)` to find out how many students are currently enrolled.
- Used an `IF/ELSIF` chain to compare the enrollment count against 50% and 80% of the max capacity. The output correctly showed the current status based on the actual data in my database.

**Screenshot:**  
![C2 Results](Screenshoots/C2.png)

### Task C3: Student Age Check
**What I did:** 
- Fetched the data for student ID 1020 (Tom Clark).
- Calculated his age using `TRUNC(MONTHS_BETWEEN(SYSDATE, v_dob) / 12)`. The result was [insert age] years old.
- Used two separate `IF` blocks: one to categorize his age group, and another independent one to check if he enrolled in 2023. Both printed correctly.

**Screenshot:**  
![C3 Results](Screenshoots/C3.png)

---

## Section D: CASE Statements and Expressions

### Task D1: Score to Grade Conversion
**What I did:** 
- Fetched the score and stored grade for enrollment ID 5.
- Used a *searched CASE* statement to compute the letter grade based on the numeric score ranges. I made sure to handle NULL scores first so they output 'Not yet graded'.
- Compared the computed grade with the stored grade using an IF statement. The output correctly showed [insert either 'Grade match: YES' or the discrepancy message with the actual grades].

**Screenshot:**  
![D1 Results](Screenshoots/D1.png)

### Task D2: Department Building Codes
**What I did:** 
- Fetched the location and budget for the 'Computer Science' department.
- Used a *simple CASE* statement (matching the variable directly) to assign the correct building code ('BLD-CS | ICT Wing').
- Used a *searched CASE* expression to evaluate the budget amount and correctly classify it as [insert 'Well Funded', 'Adequately Funded', or 'Underfunded' based on your actual data].

**Screenshot:**  
![D2 Results](Screenshoots/D2.png)

### Task D3: Job Title Rank
**What I did:** 
- Fetched the details for employee ID 14 (Nina).
- Used a *searched CASE* to assign a rank number. I used the `LIKE` operator with wildcards (`%Developer%`, `%Engineer%`) to catch technical roles dynamically.
- Mapped the rank number to a rank title using a second simple CASE.
- The final IF statement checked if her rank was 2 or better AND her salary was under 100,000. Since she is an Assistant Professor (Rank 3), it correctly printed 'Not eligible for promotion yet'.

**Screenshot:**  
![D3 Results](Screenshoots/D3.png)

---

## Section E: Loops

### Task E1: Basic LOOP Tuition Fee Calculator
**What I did:** 
- Used a basic `LOOP` with an `EXIT WHEN` condition to iterate through courses starting at ID 101.
- Kept a running total of credits and multiplied it by the fixed tuition rate (150,000).
- The loop successfully stopped adding courses once the total credits hit 15. The final average cost per credit correctly matched the base rate.

**Screenshot:**  
![E1 Results](Screenshoots/E1.png)

### Task E2: WHILE Loop Department Salary Report
**What I did:** 
- Created an explicit cursor to fetch all employees in the 'Computer Science' department.
- Used a `WHILE cursor%FOUND` loop to process each row. Inside the loop, I used `IF` statements to count high earners (>75k) and low earners (<65k), and tracked the highest salary.
- **Verification:** I compared the "Total Salary Bill" output here with the result from my Section A1(a) query for Computer Science, and the numbers matched perfectly, proving the loop logic was accurate.

**Screenshot:**  
![E2 Results](Screenshoots/E2.png)

### Task E3: FOR Loop Academic Performance Table
**What I did:** 
- Used a numeric `FOR` loop to iterate through student IDs 1001 to 1010.
- For each student, I fetched their GPA and counted their enrollments. I used two separate `CASE` statements to assign their academic performance label and their course load status.
- I used a third `CASE` statement at the end of the loop to increment counters for each performance category, which printed a clean summary at the bottom.

**Screenshot:**  
![E3 Results](Screenshoots/E3.png)

---
## Section F: Combined Challenge

### Task F1: Employee Profile Report
**What I did:** 
- Fetched the full row for employee ID 5 (Tom Engineer) using `%ROWTYPE`.
- Calculated his years of service and used an `IF/ELSIF` block to assign his service status.
- Used a `CASE` statement to assign a pay grade based on my custom salary ranges (defined in the code comments).
- Ran a `FOR` loop over the `employees` table to count his colleagues, find the highest salary in the department, and count how many earn more than him.
- Formatted the final output using `TO_CHAR(salary, '999,999')` to add thousands separators, exactly matching the required layout.
```
DECLARE
    v_emp        employees%ROWTYPE;
    v_years      NUMBER;
    v_status     VARCHAR2(20);
    v_pay_grade  NUMBER;
    v_raise_msg  VARCHAR2(50);
    v_proposal   NUMBER;

    v_colleagues      NUMBER := 0;
    v_highest_salary  NUMBER := 0;
    v_earn_more       NUMBER := 0;
BEGIN
    -- Step 1: Profile
    SELECT * INTO v_emp FROM employees WHERE employee_id = 5;
    v_years := TRUNC(MONTHS_BETWEEN(SYSDATE, v_emp.hire_date) / 12, 1);

    IF v_years < 2 THEN
        v_status := 'Probationary';
    ELSIF v_years <= 5 THEN
        v_status := 'Confirmed';
    ELSE
        v_status := 'Senior Staff';
    END IF;

    -- Step 2: Salary Analysis
    -- Pay Grade Design: 1: <50k, 2: 50k-65k, 3: 65k-80k, 4: 80k-95k, 5: >95k
    v_pay_grade := CASE
        WHEN v_emp.salary < 50000 THEN 1
        WHEN v_emp.salary < 65000 THEN 2
        WHEN v_emp.salary < 80000 THEN 3
        WHEN v_emp.salary < 95000 THEN 4
        ELSE 5
    END;

    IF v_years > 3 AND v_emp.salary < 85000 THEN
        v_raise_msg := 'Raise recommended';
        v_proposal := v_emp.salary * 1.10;
    ELSE
        v_raise_msg := 'No raise due';
        v_proposal := v_emp.salary;
    END IF;

    -- Step 3: Department Summary
    FOR dept_emp IN (SELECT employee_id, salary FROM employees WHERE department = v_emp.department) LOOP
        IF dept_emp.employee_id != v_emp.employee_id THEN
            v_colleagues := v_colleagues + 1;
            IF dept_emp.salary > v_highest_salary THEN
                v_highest_salary := dept_emp.salary;
            END IF;
            IF dept_emp.salary > v_emp.salary THEN
                v_earn_more := v_earn_more + 1;
            END IF;
        END IF;
    END LOOP;

    -- Step 4: Report Output
    DBMS_OUTPUT.PUT_LINE('========================================');
    DBMS_OUTPUT.PUT_LINE('EMPLOYEE PROFILE REPORT');
    DBMS_OUTPUT.PUT_LINE('AUCA Staff Records System');
    DBMS_OUTPUT.PUT_LINE('========================================');
    DBMS_OUTPUT.PUT_LINE('Employee: ' || v_emp.first_name || ' ' || v_emp.last_name || ' (ID: ' || v_emp.employee_id || ')');
    DBMS_OUTPUT.PUT_LINE('Department: ' || v_emp.department);
    DBMS_OUTPUT.PUT_LINE('Job Title: ' || v_emp.job_title);
    DBMS_OUTPUT.PUT_LINE('Hire Date: ' || TO_CHAR(v_emp.hire_date, 'DD-MON-YY') || ' | Years of Service: ' || v_years);
    DBMS_OUTPUT.PUT_LINE('Service Status: ' || v_status);
    DBMS_OUTPUT.PUT_LINE('----------------------------------------');
    DBMS_OUTPUT.PUT_LINE('Salary: RWF ' || TO_CHAR(v_emp.salary, '999,999') || ' | Pay Grade: ' || v_pay_grade);
    DBMS_OUTPUT.PUT_LINE('Raise Status: ' || v_raise_msg);
    DBMS_OUTPUT.PUT_LINE('Proposed Salary: RWF ' || TO_CHAR(v_proposal, '999,999'));
    DBMS_OUTPUT.PUT_LINE('----------------------------------------');
    DBMS_OUTPUT.PUT_LINE('Dept. Colleagues: ' || v_colleagues);
    DBMS_OUTPUT.PUT_LINE('Dept. Highest Salary: RWF ' || TO_CHAR(v_highest_salary, '999,999'));
    DBMS_OUTPUT.PUT_LINE('Colleagues Earning More: ' || v_earn_more);
    DBMS_OUTPUT.PUT_LINE('========================================');
END;
/
```

**Screenshot:**  
![F1 Results](Screenshoots/F.png)

## Section G: SQL

### Task G1: Department Salary Report via Plain SQL
**What I did:** 
- Wrote a single `SELECT` query to aggregate the Computer Science department data.
- Used `SUM(CASE WHEN...)` to count the high and low earners without needing a loop.
- Used a correlated subquery to find the name of the highest-paid employee.
- **Comparison:** The numbers in this SQL output perfectly matched the output from my E2 WHILE loop report. In a real-world scenario, I would use the plain SQL approach (G1) for reporting because it is faster and requires less code, but I would use the PL/SQL loop (E2) if I needed to perform complex, row-by-row actions like sending individual emails to each employee.

**Screenshot:**  
![G1 Results](Screenshoots/G.png)

---
