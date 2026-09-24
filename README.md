# SQL Assignment: How to Run the Queries

Oracle SQL solutions for the INSY 8311 university database assignment (Sections A to F).

| File | Purpose |
|---|---|
| `solutions.sql` | All queries (A1 to F1), plus optional sanity checks at the bottom |
| `SQL_Assignment_Report.docx` | Report: approach, lessons learned, challenges, improvements |
| `README.md` | These instructions |

## 1. What you need

- **Oracle Database XE** (21c) and **SQL Developer**, installed as described in the course install guide (*Oracle_SQL_Developer_Install_Guide.pdf*). Install the database first, then SQL Developer.
- The `lecturer` user created in **Part 1** of the guide (inside the `XEPDB1` pluggable database), with the table, view and sequence privileges granted there. `CREATE VIEW` is needed for E4.

## 2. Create the tables and data

Do this once, connected as `lecturer` (see step 3 for connection settings). Run the scripts from Part 2 of the install guide in this order:

1. `STUDENTS` table, `student_seq`, 50 inserts, `COMMIT`
2. `COURSES` table, `course_seq`, 15 inserts, `COMMIT`
3. `ENROLLMENTS` table, `enrollment_seq`, inserts, `COMMIT`
4. `EMPLOYEES` table, `employee_seq`, 40 inserts, `COMMIT`
5. `DEPARTMENTS` table, `dept_seq`, 6 inserts, `COMMIT`

Tips when copying from the PDF:
- Paste into a SQL Developer worksheet and check that no value is split across two lines (for example the phone number `'111-` followed by `0002'`).
- Where two statements ended up on one line at a page break, put the second one on its own line.
- Run the file as a script with **F5**, not one statement at a time.

Check the data loaded:

```sql
SELECT COUNT(*) FROM students;      -- 50
SELECT COUNT(*) FROM courses;       -- 15
SELECT COUNT(*) FROM enrollments;   -- 75
SELECT COUNT(*) FROM employees;     -- 40
SELECT COUNT(*) FROM departments;   -- 6
```

## 3. Connect in SQL Developer

Click the green **+** in the Connections panel and use:

| Field | Value |
|---|---|
| Connection Name | anything you like |
| Username | `lecturer` |
| Password | the one you set for `lecturer` |
| Hostname | `localhost` |
| Port | `1521` |
| **Service name** | **`XEPDB1`** |

Choose **Service name**, not SID. The install guide lists `SID: XE`, but that points at the root container, and the `lecturer` account only exists inside `XEPDB1`. If you connect with SID `XE` you will normally get `ORA-01017: invalid username/password`.

Click **Test**, then **Connect**. To confirm it works, run `SELECT 1 FROM DUAL;`.

## 4. Run the queries

### SQL Developer (recommended)

1. **File > Open** and select `solutions.sql`.
2. To run one query, click inside it and press **Ctrl+Enter** (or **F9**).
3. To run the whole file, press **F5** (Run Script). Read section 5 first.

### SQL\*Plus

```bash
sqlplus lecturer/your_password@localhost:1521/XEPDB1
```

```sql
@/full/path/to/solutions.sql
```

## 5. Be careful with Section E

Sections A to D and F only read data and are safe to re-run. Section E changes the database.

| Statement | Effect | Note |
|---|---|---|
| **E1** `ALTER TABLE` | Adds `advisor_id` to `STUDENTS` | Run **once**. Running it again fails with `ORA-01430: column being added already exists`. |
| **E2** `UPDATE` | Raises Engineering salaries by 5% | Should update 6 rows. Every extra run raises salaries again, so run it once. |
| **E3** `SELECT`, then `DELETE` | Removes matching enrollments | The `SELECT` should show 5 rows on the sample data. Run it first, then the `DELETE`. |
| **E4** `CREATE VIEW` | Creates `honor_roll` | Uses `CREATE OR REPLACE`, so it is safe to re-run. |

Suggested order:

1. Run A to D and note the results.
2. Run E1.
3. Run E2 and E3, check the row counts, then `COMMIT;` (or `ROLLBACK;` to undo).
4. Run E4, then `SELECT * FROM honor_roll;`.
5. Run F1.

If you press F5 on the whole file, later results will reflect the changes made in Section E (for example the deleted enrollments).

## 6. Two queries return no rows (this is expected)

On the sample data every student and every course has at least one enrollment, so:

- **C4** (students with no enrollments) returns 0 rows
- **D4** (courses with no enrollments) returns 0 rows

To prove they work, run the optional sanity-check block at the bottom of `solutions.sql`. It inserts a temporary student and course, runs both queries, and issues `ROLLBACK`. Finish or commit Section E before running it, because `ROLLBACK` undoes everything since your last commit.

## 7. Troubleshooting

| Error | Likely cause and fix |
|---|---|
| `ORA-01017: invalid username/password` | Wrong password, or you connected with SID `XE`. Use service name `XEPDB1`. |
| `ORA-12541: no listener` or connection timeout | The database is not running. Start the `OracleServiceXE` and `OracleOraDB21Home1TNSListener` services in Windows Services. |
| `ORA-00942: table or view does not exist` | You are connected as a different user than the one that created the tables. Connect as `lecturer`. |
| `ORA-00918: column ambiguously defined` | A column such as `enrollment_date` or `status` exists in both tables. Put the table alias in front of it. |
| `ORA-01031: insufficient privileges` | The privilege was not granted. Re-run the `GRANT` statements from Part 1 of the guide (`CREATE VIEW` for E4). |
| `ORA-01430: column being added already exists` | E1 was already run. Skip it. |
| `ORA-00911: invalid character` when loading data | Two statements are on one line, or a value is split across lines. Fix the pasted text. |
