# Assignment 2: PL/SQL Fundamentals
Buregeya Teta Samuella - 28288

## 1. How to Run
1. Open Oracle SQL Developer and connect as the `lecturer` user on XEPDB1.
2. Run `SET SERVEROUTPUT ON;` at the beginning of the session. This will help to see DBMS_OUTPUT.PUT_LINE results.
3. Open `28288_Buregeya_Teta_Samuella_assignment2.sql`.
4. Run each block alone using Ctrl+Enter or f5 (also known as run Statement) in order from Section A through G.
5. Each block with (DECLARE...BEGIN...END;/) can be run independently when SERVEROUTPUT is at the beginning.
6. Section A and G are plain SQL select statements not PL/SQL blocks they run the same way.


## 2. Schema Used
STUDENTS, COURSES, ENROLLMENTS, EMPLOYEES, DEPARTMENTS.

## 3. Section A1: Why a Single Join Gives Wrong Counts
Joining employees and courses to departments in one query makes each employee row paired with every matching course row for that department hence multiplying both counts which makes the `COUNT(employee_id)` and any salary sum greater than real totals. 

To solve this we can join employees separately (or use left join) and count courses with an independent correlated subquery, keeping the two aggregations from colliding.

## 4. Implementation Approach
- **PL/SQL anonymous blocks:** A `DECLARE...BEGIN...END;`/ standalone block  was used to solve from sections B to F and it was outputted in as `DBMS_OUTPUT.PPT_LINE` so that it could fit our assignment layouts. 
- **Variable declaration & types:** To avoid hardcoding data types, the system used `%TYPE` and `1%ROWTYPE` as dynamic reference for the column/row structures. 
- **Control structures:** Here I used search and simple `CASE` statements with `IF/ELSIF/ELSE` for grade mapping, ranking, and threshold checks.
- **Loops:** I applied a basic `LOOP` for E1 and a cursor-driven `WHILE` loop for E2 and a numeric `FOR` loop for E3 and F1 Step 3.

## 5. Lessons Learned & Challenges

**Lessons learned:**
- PL/SQL's `DBMS_OUTPUT.PUT_LINE` cannot print a boolean immediately so t must be turned into a text first.
- Instead of declaring a separate variable per column, we can let `%ROWTYPE` be used for fetching the whole row into a structured variable .
- Correlated subqueries and outer joins have different uses mixing join-based counts with a second join (instead of a subquery) ruins the aggregate as it happened in section A1.

**Challenges faced:**
- Applying `NVL` well when a null commission or score needed a default value before using it in calculation.

- Checking loop exit conditions closely to avoid an endless loop or an false final total.
