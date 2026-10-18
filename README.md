# Assignment 3 - Cursors and Advanced Data Processing

**Student:** Ngarambe Owen Bruno  
**Student ID:** 28038  
**Database:** Oracle XE 21c, XEPDB1, LECTURER account

## Files

- `28038_assignment3.sql` - Complete SQL and PL/SQL code
- `28038_ngarambe_owen_bruno_assignment3_report_simple.docx` - Word report with code and output screenshots

## Setup

I connected to the LECTURER account in XEPDB1 and enabled output:

```sql
SET SERVEROUTPUT ON SIZE UNLIMITED;
```

## How to run the work

1. Open `28038_assignment3.sql` in Oracle SQL Developer.
2. Select the LECTURER connection.
3. For A1, highlight the SELECT query and press Ctrl+Enter.
4. For the PL/SQL tasks, highlight the complete block from `DECLARE` or `BEGIN` to the final `/`.
5. Press F5 and read the result in Script Output.
6. B1, B2 and F1 use ROLLBACK, so their changes are not permanent.

## What I tested

| Task | Result |
|---|---|
| A1 | 28 students returned |
| A2 | 11 Low, 4 Moderate and 0 High Demand courses |
| B1 | 8 enrollments updated, then rolled back |
| B2 | Missing and existing enrollment cases worked |
| C1 | 12 students, average GPA 3.71 |
| C2 | Top 5 employees printed |
| D1 | Three course rosters printed |
| D2 | 22 employees above department average |
| E1 | HONOURS 17, PROBATION 8, NEW_INTAKE 12 |
| F1 | 3 scores curved, then rolled back |
| G1 | 10 courses processed; CS501 had average 93.75 |

## What I learned

- An explicit cursor uses OPEN, FETCH and CLOSE.
- Cursor attributes show the state and result of a cursor.
- A cursor FOR loop reduces the amount of code.
- Cursor parameters allow one cursor to work with different values.
- WHERE CURRENT OF updates the row currently being processed.

## Challenge I faced

My local course IDs started at 102 instead of 101. I used the matching local IDs while testing, but the final SQL file follows the IDs written in the assignment. I also learned to select the complete PL/SQL block before running it.