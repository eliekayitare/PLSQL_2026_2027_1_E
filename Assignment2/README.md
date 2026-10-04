# INSY 8311 – Assignment 2: PL/SQL Fundamentals

**Student Name:** Umutoniwase Joyeuse
**Student ID:** 28817


## Overview

This assignment focuses on PL/SQL variables, conditions, CASE statements, loops, `SELECT INTO`, `%TYPE`, `%ROWTYPE`, and `DBMS_OUTPUT`.

## Approach

I first tested the SQL queries in Section A. I then used anonymous PL/SQL blocks in Sections B to F, displaying results with `DBMS_OUTPUT.PUT_LINE`. I used `%TYPE` and `%ROWTYPE` for variables, conditional statements for decision-making, CASE expressions for classification, and loops for repeated processing.

## HOW I RAN THE QUESTIONS
SQL Questions

For questions that required normal SQL queries, I:

opened the assignment .sql file.
Selected the query or clicked inside it.
Pressed Ctrl + Enter to run the statement.
Checked the results in the Query Result tab.

## Section A – SQL Queries

I used joins, aggregate functions, subqueries, and `HAVING` to summarize department information and identify departments whose salary bills exceeded their budgets. Joining employees and courses directly could inflate counts because multiple matching rows would multiply each other.

## PL/SQL Questions

For questions requiring PL/SQL blocks, I:

Enabled DBMS Output from View → DBMS Output.
Selected the lecturer_XE connection using the green + button.
Selected the complete PL/SQL block.
Pressed F5 (Run Script).
Checked the output in the DBMS Output panel.

## Section B – Variables

* **B1:** Declared variables and displayed course information, date, credits, and a Boolean result.
* **B2:** Used `%TYPE` and `SELECT INTO` to retrieve course information.
* **B3:** Used `%ROWTYPE` to retrieve an employee record and calculate years of service.

## Section C – Conditional Statements

* **C1:** Used `IF/ELSIF/ELSE` to classify an employee based on salary and commission and calculate potential earnings.
* **C2:** Counted course enrollments and determined course availability.
* **C3:** Calculated a student's age, age category, and enrollment cohort.

## Section D – CASE Statements

* **D1:** Used a searched CASE to calculate a grade and compare it with the stored grade.
* **D2:** Used CASE expressions to determine a department's building code and budget status.
* **D3:** Classified an employee's job rank and checked promotion eligibility.

## Section E – Loops

* **E1:** Used a basic LOOP to calculate course tuition until the required credit threshold was reached.
* **E2:** Used a WHILE loop to calculate salary statistics for Computer Science employees.
* **E3:** Used a numeric FOR loop to classify students by academic performance and course load.

## Section F – Employee Report

* **F1:** Used `%ROWTYPE`, conditions, CASE, and a FOR loop to prepare an employee report containing years of service, pay grade, promotion recommendation, and colleague salary comparisons.

## Section G – SQL Comparison

* **G1:** Used a SQL query to calculate Computer Science employee salary statistics and compare them with the results from E2.

## Conclusion

This assignment helped me practice PL/SQL variables, conditional statements, CASE expressions, and loops. It also improved my understanding of retrieving database records and displaying calculated results.
