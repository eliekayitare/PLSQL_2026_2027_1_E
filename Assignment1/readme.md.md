# Assignment 1 

**Student:** Ngarambe Owen Bruno  
**Student ID:** 28038  
**Database:** Oracle XE 21c, XEPDB1, LECTURER account

## Files

- `28038_ngarambe_owen_bruno_assignment1.sql` — All queries A1–F1 with inline comments
- `28038_ngarambe_owen_bruno_assignment1.pdf` — Report with testing approach and challenges

## Setup

Connect to Oracle SQL Developer using the `Lecturer` connection (LECTURER account, XEPDB1 container). The schema must have STUDENTS, COURSES, ENROLLMENTS, EMPLOYEES, DEPARTMENTS already loaded.

Verify connection:
```sql
SELECT USER, SYS_CONTEXT('USERENV', 'CON_NAME') FROM dual;
```
Expected: `LECTURER` / `XEPDB1`

## Running the queries

**Sections A–D:** Highlight each query (SELECT...;) and press Ctrl+Enter. Results appear in Query Results pane. No need to close between queries.

**Section E:** Run individually:
- **E1**: Run ALTER TABLE once. Check with SELECT column_name FROM user_tab_columns WHERE table_name='STUDENTS' AND column_name='ADVISOR_ID' to avoid duplicate errors.
- **E2**: SAVEPOINT → UPDATE → SELECT → ROLLBACK. Keep autocommit off. 6 rows updated, then rolled back.
- **E3**: SELECT preview → SAVEPOINT → DELETE → SELECT count → ROLLBACK. 5 rows deleted, then rolled back.
- **E4**: Run CREATE VIEW once. Then SELECT * FROM honor_roll returns 17 rows.

**Section F:** Highlight F1 and press Ctrl+Enter. Window function ranks students by GPA within each enrollment_date cohort.

## Test results

| A1 | A2 | A3 | A4 | B1 | B2 | B3 | B4 | B5 | C1 | C2 | C3 | C4 | C5 | D1 | D2 | D3 | D4 | E4 | F1 |
|----|----|----|----|----|----|----|----|----|----|----|----|----|----|----|----|----|----|----|---|
| 25 | 5  | 50 | 25 | 6  | 15 | 5  | 50 | 1  | 75 | 15 | 40 | 0  | 6  | 10 | 9  | 5  | 0  | 17 | 50 |

**Notable results:**
- A3 returned all 50 students (no GPA filter removes no one)
- B5: highest 3.9, lowest 2.7, average 3.386
- C4, D4: empty results (no students without enrollments, no courses without enrollments)
- E4 (honor roll): 17 students with GPA ≥ 3.7

## Key observations from testing

1. LEFT JOINs needed for B2, C2 — INNER JOIN silently dropped required rows.
2. Correlated subqueries (D2, D3) required scoping aggregates to each row's group; first attempts used plain subqueries.
3. CASE boundaries (A3) needed spot-checks at GPA = 3.7 and 3.0.
4. Self-join aliases (C3) made logic readable; without them, confusing.
5. Hardcoding tempted me (D1), but deriving values with SQL was more robust.
6. DELETE (E3) — ran SELECT first, caught missing `status='Active'` condition.

## Challenges

- **LEFT vs. INNER**: Which table drives the result set? Had to think through join direction.
- **Correlated subqueries**: Forgetting to reference outer row (e.g., `e.department`) returned wrong results.
- **HAVING vs. WHERE**: Initially used WHERE post-grouping; had to move to HAVING for aggregate filters.
- **Column aliases**: Queries returned cryptic names (MAX(gpa)) until explicit aliasing.
- **NULL handling**: NVL/CASE for "No Manager" required explicit logic; NULL doesn't auto-display as text.
- **Data validation**: Running SELECT before DELETE caught errors.

