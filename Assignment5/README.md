# AUCA Registrar Module 2.0 --- Assignment 5

## Student and course information

  Field        Details
  ------------ ------------------------------------------------
  Course       INSY 8311 --- Database Development with PL/SQL
  Student      Mugabe Alexis
  Student ID   20251SEN154
  Database     Oracle XEPDB1
  Git branch   `20251SEN154_mugabe_alexis_assignment5`

## 1. Project overview

This project implements Registrar Module 2.0 using Oracle PL/SQL
packages. The solution separates shared constants, reusable utility
functions, registrar operations, reporting routines, integration tests,
and package-management checks.

## 2. Project files and execution order

Run these scripts in order:

1.  `01_setup_and_baseline.sql` --- creates the audit table and sequence
    only when absent, then runs the required baseline queries.
2.  `02_reg_constants_pkg.sql` --- creates the specification-only
    package containing shared constants.
3.  `03_reg_util_pkg.sql` --- creates read-only SQL-callable helper
    functions and overloaded routines.
4.  `04_registrar_pkg.sql` --- creates enrollment, score-recording,
    GPA-recalculation, validation, audit-logging, and session-state
    routines.
5.  `05_report_pkg.sql` --- creates tuition functions, the student
    transcript procedure, and the course-report procedure.
6.  `06_integration_test.sql` --- runs the P1--P15 integration tests and
    performs rollback verification.
7.  `07_package_management.sql` --- checks package status and
    dependencies, recompiles the registrar package body, and performs
    guarded legacy-object retirement.

Connect to the correct schema in Oracle XEPDB1 before running the
scripts. Enable DBMS Output when executing PL/SQL blocks that print
messages. Do not run package management until the packages compile
successfully and dependency checks have been reviewed.

## 3. Existing Assignment 4 schema

The Assignment 4 project documentation identifies these columns:

**STUDENTS:** `STUDENT_ID`, `FIRST_NAME`, `LAST_NAME`, `STATUS`, `GPA`

**COURSES:** `COURSE_ID`, `COURSE_CODE`, `COURSE_NAME`, `MAX_STUDENTS`,
`INSTRUCTOR`, `DEPARTMENT`

**ENROLLMENTS:** `ENROLLMENT_ID`, `STUDENT_ID`, `COURSE_ID`,
`ENROLLMENT_DATE`, `STATUS`, `SCORE`, `GRADE`

**Sequences:** `ENROLLMENT_SEQ`; `REGISTRAR_LOG_SEQ` (created in
Assignment 4, if present).

### Required schema verification

Assignment 5 also uses `COURSES.CREDITS` to calculate tuition and
`COURSES.SEMESTER` for the package initialization message. These columns
are not listed in the Assignment 4 schema summary. Before compiling,
verify the actual table definition:

``` sql
DESC COURSES;
```

If either column is missing or has a different name, confirm the
official schema with the lecturer before changing the scripts. Do not
silently substitute another column.

Inspect the existing audit table before running the setup script:

``` sql
DESC REGISTRAR_LOG;
```

If `REGISTRAR_LOG` already exists, confirm that its columns and
constraints are compatible with Assignment 5. An existing table name
alone does not prove that its structure is correct.

## 4. Package architecture and dependencies

  -----------------------------------------------------------------------
  Package                 Responsibility          Dependencies
  ----------------------- ----------------------- -----------------------
  `REG_CONSTANTS_PKG`     Shared grade            None
                          thresholds, score       
                          limits, GPA rules,      
                          tuition rate, statuses, 
                          and audit-action        
                          constants               

  `REG_UTIL_PKG`          Read-only helper        `REG_CONSTANTS_PKG`
                          functions and           
                          overloaded utility      
                          routines                

  `REGISTRAR_PKG`         Enrollment, score       `REG_CONSTANTS_PKG`,
                          recording, GPA          `REG_UTIL_PKG`
                          recalculation,          
                          validation, audit       
                          logging, and session    
                          counters                

  `REPORT_PKG`            Tuition calculations,   `REG_CONSTANTS_PKG`,
                          student transcripts,    `REG_UTIL_PKG`
                          and course reports      
  -----------------------------------------------------------------------

`REG_CONSTANTS_PKG` contains only public constants and no executable
subprograms, so it does not require a package body.

`REG_UTIL_PKG` provides SQL-callable, read-only functions. The
course-code version of `SEATS_LEFT` delegates to the course-ID version.

`REGISTRAR_PKG` exposes the required registrar operations through its
specification. Internal validation, audit logging, counters, timestamps,
and the current-semester variable remain private in the package body.

`REPORT_PKG` exposes tuition functions and report procedures. Cursor
declarations and report-processing variables remain private
implementation details.

### Overloading

Overloaded routines must have distinguishable parameter lists:

-   `STUDENT_NAME(NUMBER)` differs from
    `STUDENT_NAME(VARCHAR2, VARCHAR2)`.
-   `SEATS_LEFT(NUMBER)` differs from `SEATS_LEFT(VARCHAR2)`.

Two one-parameter overloads that both accept `NUMBER` cannot be
distinguished by Oracle and should not be declared as separate
overloads.

## 5. Private package elements

The following implementation details remain private in the relevant
package body:

-   **`CAN_ENROLL`** --- performs ordered enrollment eligibility checks.
    Callers should use `ENROLL_STUDENT` rather than bypassing the
    enrollment operation.
-   **`LOG_ACTION`** --- centralizes audit inserts and keeps audit
    implementation details out of the public interface.
-   **Session counters and start timestamp** --- maintain per-session
    operational statistics in package memory.
-   **Current-semester variable** --- stores the semester value loaded
    during package initialization, as required by the assignment.
-   **Report cursors and local variables** --- support report processing
    without exposing internal implementation details.

## 6. README questions

### Q1. Why does `REG_CONSTANTS_PKG` have no body, and what happens if the tuition constant changes?

The package contains only public constant declarations and no executable
subprogram implementation, so a package body is not required.

Changing a constant declared in the package specification changes the
public package specification. Oracle may invalidate dependent PL/SQL
units; check their status and recompile them as needed.

### Q2. When does package initialization run?

A package initialization section runs the first time the package is
referenced in a database session. Package state is then maintained for
that session. A later reference in the same session does not rerun
initialization. A new database session receives fresh package state and
runs initialization when the package is first referenced.

Record the actual initialization message produced by your database. Do
not report output that you have not observed.

### Q3. Why do package counters not roll back?

Package counters are PL/SQL variables stored in session memory, not
transactional table rows. A SQL `ROLLBACK` reverses transactional
database changes, such as enrollment and audit-table inserts, but does
not automatically restore ordinary package-variable values.

Use the package reset procedure when the assignment requires session
counters to be cleared. Record the actual before-and-after output from
your test run.

### Q4. How does changing a package body differ from changing its specification?

The package specification defines the public interface used by callers.
Changing the body while preserving the specification does not change
that interface, so dependent callers generally do not need recompilation
solely because of a body-only change.

Changing the specification can affect dependent objects and may
invalidate them. Check `USER_OBJECTS` and `USER_ERRORS` after package
changes.

## 7. Integration test checklist (P1--P15)

Run `06_integration_test.sql` against the official Assignment 5 baseline
dataset. The expected outcomes below are the assignment's stated
expectations. Record actual output from your own database run; do not
mark a test as passed without verifying it.

  -----------------------------------------------------------------------
  Test                    Expected result         Actual result
  ----------------------- ----------------------- -----------------------
  P1                      Student is enrolled     Record observed output

  P2                      Rejected:               Record observed output
                          `ALREADY ENROLLED`      

  P3                      Rejected: `GPA TOO LOW` Record observed output

  P4                      Rejected:               Record observed output
                          `STUDENT NOT ACTIVE`    

  P5                      Rejected: `COURSE FULL` Record observed output

  P6                      Rejected:               Record observed output
                          `COURSE NOT FOUND`      

  P7                      Both `SEATS_LEFT`       Record both returned
                          overload calls return   values
                          `14`                    

  P8                      Score saved as `87.5`,  Record observed output
                          grade `B`               

  P9                      Invalid score rejected; Record observed output
                          existing score remains  
                          unchanged               

  P10                     GPA changes from `2.80` Record actual old and
                          to `3.05`               new GPA

  P11                     Tuition values match    Record actual tuition
                          the assignment baseline values

  P12                     Enrolled `1`, rejected  Record actual counter
                          `5`, scores saved `1`,  values
                          scores rejected `1`,    
                          GPA updates `1`         

  P13                     All session counters    Record actual counter
                          are `0` after reset     values

  P14                     External call to        Record the exact
                          private `CAN_ENROLL`    compiler error
                          fails with `PLS-00302`  

  P15                     After rollback, there   Record both query
                          are `75` enrollment     results
                          rows and no test log    
                          rows                    
  -----------------------------------------------------------------------

### Test-data requirement

The expected results assume the lecturer's specified baseline data and
the exact student IDs and course IDs/codes used by the assignment. If
your database does not match that baseline, stop and confirm or restore
the official test data with the lecturer. Do not change expected results
to make a test appear successful.

After the integration test completes its rollback, verify the row
counts:

``` sql
SELECT COUNT(*) AS enrollment_count
FROM enrollments;

SELECT COUNT(*) AS registrar_log_count
FROM registrar_log;
```

## 8. Lessons learned and challenges

Complete this section using your actual implementation and test
experience. Include specific examples where applicable:

-   How `IN`, `OUT`, and `IN OUT` parameters were used.
-   How explicit and parameterized cursors were processed.
-   How `SQL%ROWCOUNT` was used to verify DML operations.
-   How exceptions were handled and reported.
-   How SQL-callable functions differ from procedures.
-   How caller-controlled transactions and `ROLLBACK` affect table
    changes.
-   Why package variables do not roll back with database transactions.
-   How audit logging records registrar operations.
-   Any compile-time or runtime errors encountered, their causes, and
    the fixes applied.

Do not claim that you encountered an error, solved a problem, or passed
a test unless that is true for your own run.

## 9. Package-management checks

Before retiring any Assignment 4 standalone routines:

1.  Confirm all Assignment 5 package specifications and bodies compile
    successfully.
2.  Review the dependency query in `07_package_management.sql`.
3.  Confirm no required object still depends on a legacy routine.
4.  Review the exact legacy-object names and the complete guarded
    retirement statements.
5.  Run the retirement section only when it is safe and authorized by
    the assignment instructions.

After recompilation, inspect invalid objects and compilation errors:

``` sql
SELECT object_name, object_type, status
FROM user_objects
WHERE object_type IN ('PACKAGE', 'PACKAGE BODY')
ORDER BY object_name, object_type;

SELECT name, type, line, position, text
FROM user_errors
ORDER BY name, sequence;
```

Do not run an incomplete or unreviewed `DROP` block.

## 10. Git submission workflow

Submit the work to the official class repository on the required
assignment branch. Do not push Assignment 5 to `main`, create a separate
repository, or open a pull request into `main` unless the lecturer
explicitly instructs you to do so.

``` bash
git clone <official-class-repository-url>
cd <class-repository-folder>

git switch -c 20251SEN154_mugabe_alexis_assignment5

# Copy the completed Assignment5 folder into the repository root.
git status
git branch --show-current

git add Assignment5
git commit -m "Assignment 5 phase 0: setup and SQL baseline"

# After implementing the constants and utility packages:
git add Assignment5
git commit -m "Assignment 5: implement constants and utility packages"

# After implementing the registrar and reporting packages:
git add Assignment5
git commit -m "Assignment 5: implement registrar and reporting packages"

# After adding and checking integration tests and package management:
git add Assignment5
git commit -m "Assignment 5: add integration tests and package management"

git push -u origin 20251SEN154_mugabe_alexis_assignment5
```

Replace `<official-class-repository-url>` and
`<class-repository-folder>` with the repository URL and folder name
provided by the lecturer.

Before pushing, verify the branch and remote:

``` bash
git branch --show-current
git status
git remote -v
```

The branch name must be `20251SEN154_mugabe_alexis_assignment5`, and the
remote must be the official class repository.

If Git reports that your author identity is unknown, configure the name
and email associated with your GitHub account:

``` bash
git config --global user.name "Your GitHub Name"
git config --global user.email "Your GitHub Email"
```

Then retry the commit. If Git reports
`src refspec ... does not match any`, check that the branch exists
locally and that at least one commit has been created:

``` bash
git branch
git log -1 --oneline
```

