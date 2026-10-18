# Assignment 3 – Cursors (INSY 8311)

**Group:** Abijuru Annabelle Marie Pierre (28929), Keza Uluat Kendra (29083)

## How to run
1. Open SQL Developer and connect as `lecturer`.
2. Open `28929_29083_assignment3.sql`.
3. Run `SET SERVEROUTPUT ON;`
4. A1: highlight the query and press **Ctrl+Enter**.
5. Other tasks: highlight one block (from `DECLARE` to `/`) and press **F5**.
6. B2: run both blocks (course 999, then course 105).
7. E1: run 4 times, changing `v_report` to `'HONOURS'`, `'PROBATION'`, `'NEW_INTAKE'` and `'OTHER'`.

## A1 result
The query returned **28 students**.

## A2 explanation
A2 runs a new query for every course (101 to 115), so it talks to the database many times. A **cursor FOR loop** would get all courses with one query, which is faster.