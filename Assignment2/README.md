
# Assignment 2: PL/SQL Fundamentals (Variables, Conditions and Loops)
* **Student Name:** Jean D'Amour NDAGIJIMANA
* **Student ID:** 20251SEN017
* **Course:** DATABASE DEVELOPMENT WITH PL/SQL
* **Course code:** INSY8311

---

## 1. Approach Used
To complete Assignment 2, I adopted a structured step-by-step approach to develop, test, and document all database queries and PL/SQL blocks:
* **Header Formatting & Standards:** Every block in the submission script was structured with standard comment headers (-- ===) to clearly distinguish tasks, maintain readability, and provide inline explanations of the logic used.
* **SQL Recap & Analysis:** I built relational queries involving LEFT JOIN, GROUP BY, aggregate functions (SUM, AVG, COUNT), and correlated subqueries to analyze department salary distributions against budget limits.
* **PL/SQL Fundamentals:** I developed blocks declaring various data types (VARCHAR2, NUMBER, DATE, BOOLEAN), strictly using %TYPE and %ROWTYPE anchor attributes to maintain schema compatibility.
* **Control Structures:** I implemented complex conditional logic using nested IF-ELSIF blocks and both simple and searched CASE statements to categorize employee salaries, student GPAs, and course availability status.
* **Iterative Loops:** I implemented different loop constructs (LOOP, WHILE, and FOR loops) alongside cursors to systematically iterate over student records, sum tuition costs, and produce departmental summary reports.
* **Comprehensive Integration:** For the final challenge, I combined record fetches, service calculations, conditional raises, and cursor comparison loops into a single cohesive PL/SQL script.
---

## 2.Relational Join Mechanics and Task E2 Verification
Joining both 'EMPLOYEES' and 'COURSES' directly to 'DEPARTMENTS' in a single query produces incorrect counts due to the following three reasons:
* **Cartesian Product Between Unrelated Child Tables:** 'EMPLOYEES' and 'COURSES' share a foreign key relationship with 'DEPARTMENTS', but they have no direct relationship with each other. Joining both child tables to 'DEPARTMENTS' simultaneously creates a Cartesian product between the employees and courses within each department, duplicating every employee row for every course found.
* **Double-Counting and Distorted Aggregates:** Because of the row multiplication caused by the join fan-out, aggregate functions like 'COUNT(employee_id)' or 'COUNT(course_id)' count duplicated records. For example, a department with 5 employees and 4 courses produces 20 joined rows, falsely reporting 20 employees and 20 courses unless costly 'COUNT(DISTINCT ...)' logic is applied.
* **Inaccurate Numeric Aggregations ('SUM' and 'AVG' Distortion):** Numeric fields such as 'salary' are duplicated across every course row for that employee. Computing 'SUM(salary)' or 'AVG(salary)' on the combined join evaluates duplicate salary figures, leading to severely inflated total salary bills and skewed average salary calculations.

## 3. Lessons Learned
Through completing this assignment, I gained key technical and practical insights into Oracle database development:
* **Strict Syntax Matching in Aliases:** I learned that double-quoted column aliases in Oracle SQL are case-sensitive and must match strictly in the ORDER BY clause. Small spelling mistakes cause direct runtime errors.
* **Data Integrity with %TYPE and %ROWTYPE:**Using anchored data types ensures that PL/SQL variables automatically adapt if the underlying database table columns are modified, preventing code breakage.
* **Handling Boolean Variables:** I learned that PL/SQL supports BOOLEAN data types internally, but DBMS_OUTPUT.PUT_LINE cannot print them directly. I successfully converted them into string representations (TRUE/FALSE) prior to output.
* **Handling NULL Values:** I reinforced my understanding of using NVL() to handle missing numeric data (such as commission percentages or unassigned salaries) during mathematical calculations to prevent null arithmetic outputs.
---

## 4. Challenges Faced
During testing and execution in Oracle SQL, I encountered several operational challenges:

## 4.1.Errors in Column Aliases:
* **Challenge:** Running a SQL recap query thrown an error due to a spelling mistake ("Toatal salary Bil") inside the ORDER BY clause.
* **Solution:** Standardized double-quote usage and carefully matched aliases between the SELECT list and the ordering logic.

## 4.2.Loop Termination Controls:
* **Challenge:** Managing explicit cursor states in WHILE loops required careful placement of FETCH statements to avoid infinite loops or processing duplicate rows.
* **Solution:** Ensured the cursor was fetched before entering the WHILE loop and re-fetched at the very end of the loop body.

## 4.3.Output Displaying in Oracle Environment:
* **Challenge:** Running PL/SQL scripts initially produced no console output.
* **Solution:** SET SERVEROUTPUT ON; at the beginning of the script execution to enable output buffer rendering for DBMS_OUTPUT.PUT_LINE.

## 5. Testing
Each SQL query and PL/SQL block was individually tested and verified in Oracle SQL Developer / SQL*Plus. The output results were cross-checked against standard set-based SQL aggregate queries to confirm mathematical accuracy. Full screenshots of each task output are documented in the accompanying PDF report.

```