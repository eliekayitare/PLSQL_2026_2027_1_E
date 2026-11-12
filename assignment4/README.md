# AUCA Registrar Module - Database Automation Engine

This repository contains the database automation module for managing student enrollments, scoring boundaries, grade distribution analytics, and live GPA tracking at AUCA. The engine is engineered entirely in Oracle PL/SQL via a collection of standalone, side-effect-free helper functions and processing procedures.

---

## 📊 Phase 0: Database Baseline Snapshots

The data matrices below document the exact condition of the administrative records prior to triggering any Phase 4 simulation blocks.

### Snapshot A: Course Allocation & Live Fill Rates
*Tracks registered volume across structural limits to identify saturated pipelines.*

 COURSE_ID COURSE_NAME                                                                                          MAX_STUDENTS CURRENT_ENROLLMENTS SEATS_REMAINING
---------- ---------------------------------------------------------------------------------------------------- ------------ ------------------- ---------------
       101 Introduction to Programming                                                                                    35                   0              35
       102 Database Management Systems                                                                                    30                   0              30
       103 PL/SQL Programming                                                                                             25                   0              25
       104 Data Structures                                                                                                30                   0              30
       105 Web Development                                                                                                35                   0              35
       106 Algorithms                                                                                                     25                   0              25
       107 Software Engineering                                                                                           30                   0              30
       108 Computer Networks                                                                                              28                   0              28
       109 Operating Systems                                                                                              30                   0              30
       110 Machine Learning                                                                                               20                   0              20
       111 Calculus I                                                                                                     40                   0              40

 COURSE_ID COURSE_NAME                                                                                          MAX_STUDENTS CURRENT_ENROLLMENTS SEATS_REMAINING
---------- ---------------------------------------------------------------------------------------------------- ------------ ------------------- ---------------
       112 Linear Algebra                                                                                                 35                   0              35
       113 Business Communication                                                                                         40                   0              40
       114 Introduction to Psychology                                                                                     45                   0              45
       115 English Composition                                                                                            35                   0              35

15 rows selected. 




### Snapshot B: Discrepant Cumulative Profile GPAs
*Isolates student profiles where the table-cached GPA column deviates from direct transactional math.*


STUDENT_ID STORED_GPA RULE_R7_GPA GPA_DIFFERENCE
---------- ---------- ----------- --------------
      1028        3.9        2.94            .96
      1015        2.7        3.64            .94
      1009        2.8        3.58            .78
      1034        3.8        3.04            .76
      1004        3.9        3.19            .71
      1021        2.9        3.54            .64
      1013          3        3.63            .63
      1018        3.9        3.28            .62
      1019        3.1        3.72            .62
      1027        2.8         3.4             .6
      1029        3.2        3.78            .58

STUDENT_ID STORED_GPA RULE_R7_GPA GPA_DIFFERENCE
---------- ---------- ----------- --------------
      1033        2.9        3.48            .58
      1022        3.8        3.24            .56
      1003        2.9        3.46            .56
      1026        3.5        2.96            .54
      1037          3        3.52            .52

16 rows selected. 



### Snapshot C: Active Ungraded Academic Records
*Identifies open enrollment lines waiting for scoring boundaries to be finalized.*

no rows selected


## Architecture and Business Rules Enforcement

Every logic block inside this engine maps back to standard AUCA registry constraints:

*  R1 & R2 (Enrollment Control):** Verified through `fn_can_enroll`. Active statuses are verified and a compound unique index constraint on `(STUDENT_ID, COURSE_ID)` stops duplicate records at the structural level.
*   **R3 & R4 (Capacity & Tier Limits):** Prevents over-allocation using `fn_seats_left`. Restricts 500-level graduate courses to profiles carrying an active GPA $\ge$ 3.0.
*   **R5 & R6 (Scoring Framework):** Fractional scores are automatically rounded to the closest `0.5` increment by `pr_round_score` before assigning letter boundaries ('A' down to 'F').
*   **R7 & R8 (Live Profile Tracking):** Real-time cumulative GPA scales on a 4.00 cap. Actions are logged to `REGISTRAR_LOG` via an isolated `PRAGMA AUTONOMOUS_TRANSACTION` framework that persists even during parent rollbacks.
*   **R9 (Purity Constraints):** No localized `COMMIT` or `ROLLBACK` strings are called inside any functions or procedures, allowing developers to manage systemic transaction chains externally.

---

## 🚀 Execution & Verification Workflow

To rebuild and verify the module from scratch, execute the following script chain sequentially inside your SQL workspace:

```sql
-- 1. Setup logging architecture & capture baseline states
01_setup_and_baseline.sql

-- 2. Compile functional rules and evaluation units
02_functions.sql

-- 3. Compile transaction modification blocks
03_procedures.sql

-- 4. Compile batch processing engines and analytical views
04_batch_and_reports.sql

-- 5. Execute registration simulation with automatic safety rollback
05_registration_day_test.sql
```
