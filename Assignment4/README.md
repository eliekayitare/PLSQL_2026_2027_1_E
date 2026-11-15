# AUCA Registrar Module - PL/SQL Procedures and Functions

**Course:** INSY 8311 – Database Development with PL/SQL  
**Assignment 4 (Project):** The AUCA Registrar Module  
**Student Name:** Dufitimana Arsene Johnkelly  
**Student ID:** 20251SEN009  
**Branch:** `20251SEN009_Dufitimana_Arsene_Johnkelly_Assignment4`  

---

## 1. Project Overview and Organization

This project implements the AUCA Registrar Module, a database management system built using stored procedures and stored functions inside Oracle Database (`XEPDB1`). The system eliminates manual inserts and updates by enforcing academic rules, auditing transactions into a dedicated logging table (`REGISTRAR_LOG`), and providing course and GPA batch reporting tools.

The project is organized in the `Assignment4/` directory with the following scripts:

- `01_setup_and_baseline.sql`: Sets up `REGISTRAR_LOG` and sequence `REGISTRAR_LOG_SEQ`, and captures the initial state via three baseline SQL queries.
- `02_functions.sql`: Implements five read-only helper functions (`fn_letter_grade`, `fn_student_name`, `fn_seats_left`, `fn_student_average`, `fn_can_enroll`).
- `03_procedures.sql`: Implements five core transactional procedures (`pr_log_action`, `pr_round_score`, `pr_enroll_student`, `pr_record_score`, `pr_recalculate_gpa`).
- `04_batch_and_reports.sql`: Implements batch GPA recalculation (`pr_recalculate_all_gpas`) and department-level course reporting (`pr_course_report`) using explicit and parameterized cursors.
- `05_registration_day_test.sql`: End-to-end integration test simulating a busy registration day (Tests T1 to T15) executed in a single atomic transaction and cleanly rolled back.

---

## 2. Business Rules Enforced

- **R1 (Active Students Only):** Only students with status `'Active'` may enroll.
- **R2 (No Duplicate Enrollment):** A student cannot enroll in the same course more than once.
- **R3 (Course Capacity):** Active enrollments must not exceed the course's `max_students`.
- **R4 (500-Level Course Prerequisite):** Courses with codes starting with digit 5 (e.g., CS501) require a student GPA of at least 3.00.
- **R5 (Score Validation and Rounding):** Scores must be between 0 and 100, and are rounded to the nearest 0.5 (e.g., 87.3 rounds to 87.5).
- **R6 (Letter Grade Mapping):** $\ge 90 \rightarrow \text{A}$, $80\text{--}89.9 \rightarrow \text{B}$, $70\text{--}79.9 \rightarrow \text{C}$, $60\text{--}69.9 \rightarrow \text{D}$, $< 60 \rightarrow \text{F}$.
- **R7 (GPA Calculation Formula):** $\text{GPA} = \min\left(\text{round}\left(\frac{\text{Average Graded Score}}{25}, 2\right), 4.00\right)$, only calculated for students with graded courses.
- **R8 (Full Audit Logging):** Every enrollment, rejection, score change, and GPA update is logged to `REGISTRAR_LOG` with the acting database `USER` and `SYSDATE`.
- **R9 (Transaction Independence):** Functions and procedures contain no `COMMIT` or `ROLLBACK`. The caller controls the transaction boundary.

---

## 3. Key Design Decisions

### Why `fn_can_enroll` Returns `VARCHAR2` Instead of `BOOLEAN`
In Oracle SQL and PL/SQL, `BOOLEAN` is purely a PL/SQL data type. The SQL engine (prior to Oracle 23c) does not support `BOOLEAN` as a native SQL data type or column type.

If `fn_can_enroll` were defined to return a `BOOLEAN`, calling it from a standard SQL statement such as:
```sql
SELECT student_id, fn_can_enroll(student_id, 103) FROM students;
```
would result in an Oracle compilation error:
```text
ORA-00902: invalid datatype
```
By returning `VARCHAR2`, `fn_can_enroll`:
1. Can be called directly from plain SQL queries (e.g., in reports and baseline snapshots).
2. Provides descriptive rejection reasons (`'STUDENT NOT FOUND'`, `'STUDENT NOT ACTIVE'`, `'COURSE NOT FOUND'`, `'ALREADY ENROLLED'`, `'COURSE FULL'`, `'GPA TOO LOW'`) or `'OK'`, avoiding separate lookups when logging rejections in `pr_enroll_student`.

### Subquery vs. Joins for Ungraded Courses
In Phase 0, the "Waiting for Grades" baseline query requires finding students with ungraded courses using `EXISTS` and a scalar subquery instead of a join. This guarantees that students without any enrollments are naturally excluded while avoiding row duplication and Cartesian grouping from joins.

---

## 4. Comparison: Phase 0 Baseline vs. Phase 3 Batch Results

- In **Phase 0 Baseline (Query 2)**, student `1050 (Xander Morris)` was the only student whose stored GPA (3.00) differed by more than 0.5 from Rule R7 (calculated GPA was 3.62, difference of 0.62).
- In **Phase 3 Batch Recalculation (`pr_recalculate_all_gpas`)**:
  - When called with the default threshold (`p_min_graded = 1`), **50 students** had their GPAs recalculated and changed, while **0** stayed the same. This is because all 50 students had minor decimal variances between the previously stored manual GPA values and the formula `avg_score / 25`.
  - When called with named notation (`p_min_graded => 3`), only **6 students** qualified (students who have completed at least 3 graded courses), and all 6 GPAs were updated to reflect the R7 formula.

---

## 5. Challenges Faced and Lessons Learned

1. **SQL\*Plus Substitution Prompts:**
   In early testing, using the ampersand character (`&`) inside comments or strings caused SQL\*Plus to prompt for variable substitution. The script was refined to avoid `&` and use plain `AND` to ensure automated execution.

2. **Explicit vs. Implicit Cursors:**
   In `pr_course_report`, using an explicit cursor (`OPEN`, `FETCH`, `CLOSE`) for courses and a parameterized inner cursor (`cur_enrollments(p_course_id)`) for enrollments made nested aggregation clean and allowed calculating course-level and department-level totals in a single pass.

3. **Transaction Control (Rule R9):**
   Ensuring zero `COMMIT` or `ROLLBACK` commands inside stored procedures guarantees that complete workflows (such as the Registration Day integration test) can run atomically and safely roll back without modifying live database tables.
