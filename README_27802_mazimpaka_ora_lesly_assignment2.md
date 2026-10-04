# PL/SQL Assignment 2 – INSY 8311

## Student Information

- ** Name:** Mazimpaka Ikirezi Ora Lesly
- ** ID:** 27802
- **Course:**  Database Development with PL/SQL
- **Assignment:** Assignment 2 – PL/SQL Fundamentals
- 

## 1. Introduction

This assignment focuses on the basic concepts of PL/SQL, including variables, `%TYPE`, `%ROWTYPE`, `SELECT INTO`, `IF/ELSIF/ELSE`, `CASE` statements, loops, and the use of `DBMS_OUTPUT.PUT_LINE`.

The work also includes a SQL recap in Section A and a plain SQL verification query in Section G. The main goal was to practise combining normal SQL statements with procedural PL/SQL logic.

## 2. Approach Used

I worked through the assignment section by section.

- **Section A:** I used normal SQL queries for department summaries and departments whose salary bill is above their budget.
- **Section B:** I practised declaring variables, using `%TYPE` and `%ROWTYPE`, fetching records with `SELECT INTO`, and printing values using `DBMS_OUTPUT`.
- **Section C:** I used `IF`, `ELSIF`, and `ELSE` to make decisions based on employee, course, and student information.
- **Section D:** I used searched and simple `CASE` statements for grades, department building codes, budget status, and employee ranking.
- **Section E:** I practised the basic `LOOP`, `WHILE`, and numeric `FOR` loops.
- **Section F:** I combined several of the earlier concepts into one employee profile report.
- **Section G:** I used a plain SQL query to verify the figures from the Computer Science employee summary.

## 3. Testing Process



I tested the SQL and PL/SQL blocks using the Oracle database provided for the assignment. Before running the PL/SQL blocks, I enabled DBMS output with:

```sql
SET SERVEROUTPUT ON
```

I ran the tasks individually so that I could identify errors and correct them before moving to the next section.

### Actual testing details

- Database/tool used: ** Oracle SQL Developer**
- Date tested: **[1.10.2026]**


## 4. Challenges Faced



One challenge I faced was **connection problems**. 

Another issue was **DBMS_OUTPUT not appearing**.



## 5. Lessons Learned

From this assignment, I learned that PL/SQL allows SQL statements to be combined with programming structures such as variables, conditions, and loops.

I also learned the importance of using `%TYPE` and `%ROWTYPE` when working with database column values because they allow variables to use the corresponding database types.

The assignment also helped me understand the difference between a normal SQL query and PL/SQL. SQL is useful for retrieving and summarising data, while PL/SQL is useful when procedural decisions, loops, and formatted output are needed.

I also learned that `DBMS_OUTPUT.PUT_LINE` is useful for displaying results from anonymous PL/SQL blocks while testing.

## 6. G1 Verification

After running E2 and G1, compare the following values:

- Total employees
- Total salary bill 
- Average salary 
- High earners
- Low earners
- Highest salary
- Highest-paid employee



## 7. Files Included

The `Assignment2` folder should contain:

1. `27802_mazimpaka_ora_lesly_assignment2.sql`
2. `27802_mazimpaka_ora_lesly_assignment2_report.pdf`
3. `README.md`

## 8. Final Check Before Pushing

- [ ] All tasks A1–G1 were tested.
- [ ] All actual output screenshots were added to the PDF.
- [ ] The G1 results were compared with E2.
- [ ] The testing date/tool and challenges in this README are based on what I actually did.
- [ ] The SQL file compiles and runs without errors.
- [ ] The work is inside the `Assignment2` folder.
- [ ] The work is on my dedicated assignment branch.
- [ ] I did not push the work to `main`.
