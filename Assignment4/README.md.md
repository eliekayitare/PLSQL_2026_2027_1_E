AUCA Registrar Module — PL/SQL Project (Assignment 4)

NAME: IRADUKUNDA Pacifique

ID: 29752

Course: Database Programming / PL/SQL Assignment4

\--- AUCA Registrar Module Project

\## How to Run the Scripts in SQL Developer

1\. Open \*\*Oracle SQL Developer\*\*.

2\. Connect to your AUCA database schema.

3\. Execute the script files sequentially from Phase 0 to Phase 3 using \*\*F9\*\* or individual blocks.

4\. For the final integration test (`05\_registration\_day\_test.sql`), open the file and press \*\*F5\*\* (\*\*Run Script\*\*) to execute the entire transaction block and verification queries simultaneously.

\## Project Structure \& Implementation Phases

\### Phase 0: Setup and SQL Baseline

\*01_setup_and_baseline.sql:

&#x20; \* Created the **registrar\_ log** audit table and **registrar\_ log\_ seq** sequence to track module actions.

&#x20; \* Implemented baseline analytical queries to evaluate course capacity fill rates, audit GPA calculations ($\\text{R7}$), and identify students awaiting grades using `EXISTS`.

**### Phase 1: Helper Functions**

\*02_helper_functions.sql:

&#x20; \* **fn\_ letter\_ grade:** Converts numerical scores into standard letter grades ($\\text{R6}$).

&#x20; \***fn\_ student \_name**: Retrieves full student names or handles missing records gracefully.

&#x20; \*fn_seats_left: Calculates remaining course capacity ($\\text{R3}$).

&#x20; \*fn_student_average: Computes a student's current graded average score ($\\text{R7}$).

&#x20; \* **fn_can_enroll**: Evaluates enrollment eligibility against rules $\\text{R1}$ through $\\text{R4}$ (checking student status, course existence, duplicate registration, course capacity, and GPA prerequisites for graduate/advanced courses).

**### Phase 2: Core Procedures \& Business Logic**

**\*03_core_procedures.sql**:

&#x20; \***pr \_log \_action**: Centralized logging procedure for tracking system transactions ($\\text{R8}$).

&#x20; \***pr_round_score**: Rounds scores to the nearest $0.5$ ($\\text{R5}$).

&#x20; \***pr_enroll_student:** Processes active enrollments or logs rejections.

&#x20; **\*pr_record_score:** Validates, rounds, and assigns grades to student scores.

&#x20; \***pr_recalculate_gpa:** Dynamically updates student GPAs upon grade changes ($\\text{R7}$).

**### Phase 3: Batch Processing and Reports**

**\*04_batch_and_reports.sql:**

&#x20; \***pr\_ recalculate \_all_gpas:** Uses cursor FOR loops over active students to batch-recalculate GPAs based on minimum graded course thresholds.

&#x20; \***pr\_ course\_ report:** Utilizes explicit outer cursors and parameterized inner cursors with `CASE` statements to generate detailed departmental summaries and grade distributions.

**### Phase 4: Integration Testing \& Verification**

\*05_registration_day_test.sql:

&#x20; \* Simulates a high-volume registration day across 7 steps within a single transaction block.

&#x20; \* Automatically verifies log outputs, tracks object validity, and concludes with a definitive `ROLLBACK` to restore baseline database state.
