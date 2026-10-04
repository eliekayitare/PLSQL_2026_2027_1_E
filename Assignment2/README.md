# Assignment 2: PL/SQL Fundamentals (Variables, Conditions and Loops)

* **Student Name:** Izere Umwali Christa
* **Student ID:** 28285
* **Course Code & Name:** INSY 8311 - Database Development with PL/SQL
---

## 1. How I Approached This Assignment

To do this assignment, I took things step by step, building on what I learned in our first SQL assignment. I tested and ran all my code inside my Git branch using our Oracle database environment (`XEPDB1`). 

* **Section A (SQL Recap):** I wrote standard queries using `LEFT JOIN`, subqueries, `GROUP BY`, and `HAVING` to summarize department budgets. *(Note: I kept my Section A output handy to double-check my answers for Task E2! Also, trying to join both `EMPLOYEES` and `COURSES` directly to `DEPARTMENTS` in the same query gives wrong counts because it mixes up the rows and makes the numbers way too high.)*
* **Section B (Variables, %TYPE, %ROWTYPE & DBMS_OUTPUT):** I created blocks using `%TYPE` and `%ROWTYPE` so my variables would automatically match table columns, and I printed my results cleanly using `DBMS_OUTPUT.PUT_LINE`.
* **Section C (IF/ELSIF/ELSE Conditions):** I used if-else statements to check employee commissions, student ages, and course seat limits.
* **Section D (CASE Statements and Expressions):** I used `CASE` statements to change grades into letter scores, assign building locations based on department names, and sort job titles.
* **Section E (Loops):** 
  * **Basic LOOP:** I built a tuition fee calculator starting from course ID `101`, using error handling (`NO_DATA_FOUND`) to safely skip missing records until I hit 15 credits.
  * **WHILE Loop:** I looped through department records to calculate salary reports and find high and low earners.
  * **FOR Loop:** I used numeric loops to check student IDs from `1001` to `1010` for their GPAs and course loads.
* **Section F (Combined Challenge):** I put multiple things together into one big block to make a full employee report, figuring out years of service, pay raises, and peer stats.
* **Section G (SQL vs. PL/SQL Comparison):** I double checked my loop math by comparing it against regular SQL queries.

---

## 2. Lessons I Learned

* I was able to understand where each query is applied and why.

---

## 3. Challenges I Faced

* I had little time to very well understand each and every query to the point that whenever I see a question I can immediately know what to use; I still have to master it.
* **Display Formatting Overflow:** When doing math for tuition and total salaries, I sometimes got formatting errors or display overflow (########). I fixed this by using wider format masks (like '9,999,999') inside TO_CHAR.

---

### File Verification Checklist
* `.sql` script file named properly (`28285_Izere_Umwali_Christa_Assignment2.sql`).
* PDF report containing all code blocks and matching output screenshots.
* This `README.md` file explaining my process, lessons learned, and challenges.