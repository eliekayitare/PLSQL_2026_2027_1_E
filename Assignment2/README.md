# Assignment 2 - PL/SQL Fundamentals

**Student:** Ngarambe Owen Bruno  
**Student ID:** 28038  
**Database:** Oracle XE 21c, XEPDB1, LECTURER account

## Files

- `28038_ngarambe_owen_bruno_assignment2.sql` — All code (A1–G1)
- `28038_ngarambe_owen_bruno_assignment2.pdf` — Report with code and screenshots

## Setup

Connect to LECTURER in XEPDB1 and run:
```sql
SET SERVEROUTPUT ON
```

## Running tasks

**A1(a), A1(b), G1:** Highlight SELECT statement, press Ctrl+Enter. Results in Query Results.

**B–F:** Highlight BEGIN...END block, press Ctrl+Enter. Output in DBMS Output pane.

**Important:** A1(a), E2, and G1 should all show Computer Science with 16 employees and RWF 1,147,000 total salary. If they don't match, there's a bug.

## What I tested

| Task | Result |
|------|--------|
| A1(a) | 6 departments (English = 0 employees) |
| A1(b) | Computer Science over budget RWF 397,000 |
| B–C | Records fetched, CASE logic applied |
| D–E | Conditions + different loop types |
| E1 | LOOP: 17 credits, RWF 2,550,000 tuition |
| E2 | WHILE: 16 employees, RWF 1,147,000 |
| E3 | FOR loop: 10 students ranked |
| F1 | Department report with salary bands |
| G1 | SQL aggregate: matches E2 (16 employees, RWF 1,147,000) |

## What I learned

**%TYPE and %ROWTYPE** — Automatic type matching. No more declaration errors.

**SELECT INTO** — Must return exactly one row. The fixed IDs work because they're unique.

**LEFT JOIN vs INNER** — A1(a) needs LEFT JOIN to keep English department (0 employees). INNER JOIN drops it.

**Correlated subquery** — Used in A1(a) for course count. Joining both EMPLOYEES and COURSES directly multiplies rows and breaks the counts.

**CASE for ranges** — Cleaner than IF/ELSIF for percentage bands and grade classifications.

**Loop accumulation** — E2 tracks salary totals inside the WHILE loop. Updates had to be in the right order.

**Formatted output** — E3 uses LPAD/RPAD so names and labels stay aligned.

**Test pieces separately** — F1 combines loops, records, CASE, and output. Tested each part first, then combined. Caught mistakes faster.

## Issues I hit

**C2 percentage ranges** — Overlapping boundaries on first run. Fixed with consistent `<`, `<=`, `>` operators.

**E3 formatting** — Variable-length names broke alignment. Added LPAD/RPAD. Tested with short and long names.

**F1 complexity** — Too many moving parts at once. Broke it into pieces: tested department loop, then employee SELECT, then CASE logic, then output formatting. Combined all together at the end.

**Cross-checking results** — First E2 run returned 15 employees instead of 16. Missed a WHERE condition. Fixed and re-ran A1(a), E2, G1—all matched after that.

## where I submitted

Branch: `28038_ngarambe_owen_bruno_assignment2`  
Folder: `Assignment2/`  