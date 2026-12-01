# REGISTRAR MODULE 2.0 – PL/SQL PACKAGES

**Institution:** Adventist University of Central Africa (AUCA)  
**Department:** Information Technology  
**Course:** INSY 8311 – Database Development with PL/SQL  
**Assignment:** Assignment 5 – Registrar Module 2.0  
**Database:** Oracle Database (XEPDB1)  
**Schema/User:** lecturer  
**Author:** KAJIBWAMI BARAKA Joel  
**Student ID:** 26091  
**Branch:** 26091_Kajibwami_Baraka_Joel_Assignment5

---

## 1. Project Overview

Registrar Module 2.0 is an Oracle PL/SQL database application developed to manage student course enrollment, academic scores, GPA calculations, tuition processing, activity logging and academic reporting.
The project is an improved version of the Registrar Module developed in Assignment 4. The previous implementation used multiple standalone functions and procedures, which made the system difficult to maintain, organize and extend.
In Assignment 5, the existing functionality is reorganized into four PL/SQL packages. Each package has a clearly defined responsibility, a public interface and, where necessary, private implementation elements.
The main objective is to create a modular, reusable, maintainable and reliable database application that follows the academic and business requirements established by AUCA.

The implementation uses Oracle PL/SQL concepts, including:
- Package specifications and package bodies.
- Public and private procedures and functions.
- Package constants and variables.
- Function overloading.
- Conditional statements (`if` and `case`).
- Explicit and implicit cursors.
- Cursor FOR loops.
- IN, OUT and IN OUT parameters.
- Exception handling.
- Package initialization sections.
- Database transactions and rollback.
- Package dependencies and management.

## 2. Project Objectives

The main objectives of Registrar Module 2.0 are:
1. Organize the previous standalone PL/SQL functions and procedures into four logical packages.
2. Centralize all fixed business values in one constants package.
3. Implement reusable utility functions for grades, score rounding, student names, available seats and currency formatting.
4. Provide student enrollment using either a course ID or a course code.
5. Validate student eligibility before allowing enrollment.
6. Record student scores and calculate letter grades.
7. Recalculate student GPAs using the specified academic formula.
8. Maintain an audit trail of important registrar activities.
9. Generate student transcripts and course reports.
10. Calculate tuition based on the credits of Active enrollments.
11. Maintain session-level statistics without requiring additional database records.
12. Verify package integration and safely retire the previous standalone objects.

## 3. System Architecture

The application follows a modular package-based architecture consisting of four main packages.

### 3.1 reg_constants_pkg

**Purpose:** Centralizes all fixed values used throughout the Registrar Module.
This package contains the public constants required by other packages.
Its constants include:
- Grade boundaries (A, B, C and D).
- Passing mark.
- Minimum and maximum score.
- Score rounding step.
- GPA divisor and maximum GPA.
- Minimum GPA required for 500-level courses.
- Tuition rate per credit.
- Active enrollment status.
- Five registrar logging action names.

**Design decision:**

The package contains only a specification because it declares constants and does not require executable procedures or functions. Centralizing fixed values avoids duplication and makes future changes easier to manage.

### 3.2 reg_util_pkg
**Purpose:** Provides shared utility functions used by other packages.

The package exposes the following functions:
Function and Responsibility 
`letter_grade` Converts a numerical score into a letter grade. 
`round_score` Rounds scores to the nearest 0.5. 
`student_name` Retrieves a student's full name using the student ID. 
`student_name` Constructs a full name from first and last names. 
`seats_left` Calculates available seats using a course ID. 
`seats_left` Calculates available seats using a course code. 
`format_rwf` Formats financial amounts in Rwandan francs. 
**Function overloading:**
Function overloading allows multiple functions to share the same name while accepting different parameter signatures.

For example:
```sql
reg_util_pkg.student_name(1001);

reg_util_pkg.student_name('john', 'doe');

reg_util_pkg.seats_left(103);

reg_util_pkg.seats_left('CS202');
```
Oracle identifies the correct function based on the supplied argument types, number and order.
The course-code version of `seats_left` calls the course-ID version to avoid duplicating the seat calculation.
All utility functions are designed not to modify database records and can be used in SQL SELECT statements.

### 3.3 registrar_pkg
**Purpose:** Handles the core operational activities of the Registrar Module.
This package manages student enrollment, score recording, GPA recalculation, activity logging and session statistics.
Its public interface contains:

Public routine and Responsibility 
`enroll_student` Enrolls a student using a course ID. 
`enroll_student` Enrolls a student using a course code. 
`record_score` Validates and records student scores. 
`recalculate_gpa` Calculates and updates a student's GPA. 
`print_session_summary` Displays the current session statistics. 
`reset_session`  Resets the session counters. 

**Private routines:**
The package body contains internal routines that are not accessible directly from outside the package.
- `can_enroll`: checks whether a student satisfies the enrollment requirements.
- `log_action`: records registrar activities in the REGISTRAR_LOG table.

**Session state:**
The package maintains five private counters:
Variable and Description 
`v_enrolled`  Number of successful enrollments. 
`v_rejected`  Number of rejected enrollments. 
`v_scores_saved`  Number of successfully recorded scores. 
`v_scores_rejected`  Number of rejected scores. 
`v_gpas_updated`  Number of GPA updates. 

It also maintains the session start time and current semester.
These variables allow the Registrar to monitor activities during a database session without creating additional database records for the counters.

**Initialization:**
The package initialization section executes automatically when the package is first referenced in a database session.
It records the session start time, retrieves the current semester and displays:

### 3.4 report_pkg

**Purpose:** Provides academic and financial reports.
The package contains four public routines:
Routine and Responsibility 

`tuition_for_student`  Calculates tuition for an individual student. 
`tuition_for_credits`  Calculates tuition from a given credit amount. 
`student_transcript`  Generates an individual student transcript. 
`course_report`  Generates reports for courses within a department. 
The tuition calculation uses the centralized tuition constant from `reg_constants_pkg`.
The `student_transcript` procedure uses a cursor FOR loop to display course information, scores, grades, GPA, total credits and tuition.
The `course_report` procedure uses an explicit outer cursor and a parameterized inner cursor to retrieve course enrollments and calculate grade distributions.

## 4. Package Dependencies

The four packages are organized to minimize duplicated logic and establish clear dependencies.

### 4.1 Dependency Explanation

**reg_constants_pkg**
This is the foundation of the system. It provides fixed values used by the other packages.

**reg_util_pkg**
Depends on `reg_constants_pkg` because it uses centralized values for grade boundaries, rounding and Active enrollment status.

**registrar_pkg**
Depends on `reg_constants_pkg` and `reg_util_pkg` because enrollment, score validation and GPA processing require shared constants and utility functions.

**report_pkg**
Depends on `reg_constants_pkg` and `reg_util_pkg` because reporting and tuition calculations require centralized rates, status values, student names, letter grades and currency formatting.


## 5. Business Rules Implemented

The system follows the ten business rules provided in Assignment 5.

Rule and Description 

R1  Only students whose status is Active may enroll. 
R2  A student cannot enroll twice in the same course.
R3  Active enrollments cannot exceed the course's maximum capacity. 
R4  Students enrolling in 500-level courses must have a GPA of at least 3.0. 
R5  Scores must be between 0 and 100 and rounded to the nearest 0.5. 
R6  Letter grades are assigned according to the specified score boundaries. 
R7  GPA is calculated using the average of graded scores divided by 25, rounded to two decimal places and capped at 4.00. 
R8  Enrollment, rejection, score and GPA changes are recorded in REGISTRAR_LOG. 
R9  Packages do not execute COMMIT or ROLLBACK; transaction control belongs to the caller. 
R10  Tuition is RWF 150,000 per credit, based on Active enrollments. 

These rules ensure that the Registrar Module maintains consistent academic and financial records.


## 8. Installation and Execution Instructions

### 8.1 Prerequisites
Before running the project, ensure that you have:
- Oracle Database installed and running.
- Access to the XEPDB1 pluggable database.
- The lecturer database user and required privileges.
- Oracle SQL Developer or SQL*Plus.
- The existing project tables: STUDENTS, COURSES, ENROLLMENTS, EMPLOYEES and DEPARTMENTS.

### 8.2 Connect to the database
Connect using the lecturer account and XEPDB1 service.

### 8.3 Enable output
Before running scripts that use DBMS_OUTPUT:
```sql
set serveroutput on;
```
In Oracle SQL Developer, also enable the DBMS Output panel for your connection.

### 8.4 Execute the SQL scripts in order
Execute the scripts in the following sequence:
```text
01_setup_and_baseline.sql
02_reg_constants_pkg.sql
03_reg_util_pkg.sql
04_registrar_pkg.sql
05_report_pkg.sql
06_integration_test.sql
07_package_management.sql
```
**Execution order is important.** The constants package must exist before the utility package is compiled, and the utility package must exist before the registrar and reporting packages are compiled.
After each package is created, verify its compilation status using USER_OBJECTS.

Example:
```sql
select
    object_name,
    object_type,
    status
from user_objects
where object_name in (
    'REG_CONSTANTS_PKG',
    'REG_UTIL_PKG',
    'REGISTRAR_PKG',
    'REPORT_PKG'
)
order by object_name, object_type;
```
The expected final status for successfully compiled package specifications and bodies is VALID.


## 9. Public and Private Package Elements

One of the important concepts demonstrated in this project is the separation of public and private package elements.

### Public elements

Public elements are declared in package specifications and can be accessed by other database programs.
Examples include:
- Constants declared in `reg_constants_pkg`.
- Utility functions declared in `reg_util_pkg`.
- Enrollment, score and GPA procedures declared in `registrar_pkg`.
- Tuition and reporting routines declared in `report_pkg`.

### Private elements

Private elements are declared only inside package bodies.

Examples include:
- `can_enroll` in `registrar_pkg`.
- `log_action` in `registrar_pkg`.
- Session counters and semester variables in `registrar_pkg`.
- Internal variables and cursor definitions used by package implementations.
Private elements improve encapsulation by preventing external programs from directly accessing internal implementation details.
This makes the application easier to maintain and protects the internal business logic.

## 10. Answers to README Questions

### Question 1: Why does reg_constants_pkg have no body, and what would need recompilation if the tuition rate changed?
The `reg_constants_pkg` package has no body because it contains only public constant declarations and does not implement executable procedures or functions.
If the tuition rate changes, the constant declaration in the package specification must be updated.
Because a package specification defines the public interface, dependent objects may become invalid and require recompilation.

### Question 2: When does the initialization section run, and what happens when the package is called again?
The initialization section runs automatically the first time a package is referenced in a database session.
It initializes the package variables, records the session start time, retrieves the current semester and displays the package loading message.
When the package is called again in the same session, the initialization section does not execute again. Existing package state remains available until it is reset or the session ends.
When a new database session begins, a new package instance is initialized, and its session variables start with their initial values.

### Question 3: Why do the session counters not return to their earlier values after ROLLBACK?
The session counters are stored in private package variables rather than database tables.
Oracle transaction control statements such as ROLLBACK reverse database modifications, including INSERT, UPDATE and DELETE operations.
However, package variables maintain session-level state independently of database transactions.
Therefore, the counters retain their updated values after ROLLBACK.
The `reset_session` procedure is used to return the counters to zero.

### Question 4: Why does changing a package body not force dependent objects to be recompiled, while changing its specification can?
A package specification defines the public interface, while the package body contains the internal implementation.
When only the package body changes, the public interface remains unchanged. Therefore, dependent objects can continue using the same procedures and functions.
However, modifying the package specification may change the public interface, including routine names, parameter types or declarations.
Such changes can invalidate dependent objects and require recompilation to maintain compatibility.

## 11. Challenges and Solutions

The development of Registrar Module 2.0 involves several important PL/SQL and database management challenges.

### Challenge 1: Organizing standalone procedures and functions

The previous implementation contained separate database objects, making the system difficult to maintain.
**Solution:**
The functionality was reorganized into four packages according to responsibility. This provides a clearer structure and improves code reuse.

### Challenge 2: Avoiding duplicated fixed values

Repeated values such as grade boundaries, tuition rates and GPA requirements can cause inconsistencies when business rules change.
**Solution:**
A centralized constants package was introduced to store fixed values and make them accessible to dependent packages.

### Challenge 3: Implementing function overloading

Supporting course identification through either a numerical ID or a course code required multiple versions of the same function and procedure names.
**Solution:**
Function and procedure overloading was implemented using different parameter signatures.

### Challenge 4: Protecting internal business logic

Some routines are required only by the package implementation and should not be accessed externally.
**Solution:**
Private functions and procedures were declared inside package bodies rather than package specifications.

### Challenge 5: Managing session statistics

The Registrar requires a summary of activities without creating additional database records for each counter.
**Solution:**
Private package variables were used to maintain session-level statistics, with separate procedures for displaying and resetting the counters.

### Challenge 6: Managing transactions

Testing enrollment and score operations can modify existing database records.
**Solution:**
The integration testing process uses ROLLBACK to restore the database to its original state after testing, while session counters are managed separately.

## 12. Lessons Learned

This project provides practical experience with advanced Oracle PL/SQL programming and database application organization.
The main lessons learned include:
1. **Package design:** How to organize related procedures, functions and constants into logical database modules.
2. **Encapsulation:** How public specifications and private package bodies control access to database routines.
3. **Function overloading:** How multiple routines can share the same name while accepting different parameter signatures.
4. **Code reusability:** How shared utility functions reduce duplicated logic.
5. **Constants management:** Why centralized values improve consistency and maintainability.
6. **Cursor management:** How explicit cursors, parameterized cursors and cursor FOR loops process database records.
7. **Session state:** How package variables maintain information during a database session.
8. **Transaction management:** The difference between database transaction changes and package session variables.
9. **Exception handling:** How database errors and validation failures can be handled appropriately.
10. **Package dependencies:** How database objects depend on other objects and why execution order matters.

## 13. Conclusion

Registrar Module 2.0 demonstrates the practical application of Oracle PL/SQL packages in developing a structured database application.
By reorganizing the previous standalone routines into four packages, the project establishes a more modular architecture with clearly defined responsibilities.
The constants package centralizes business values, the utility package provides reusable functions, the registrar package manages operational activities, and the reporting package provides academic and financial information.
The implementation also demonstrates important database programming concepts, including function overloading, encapsulation, session state, cursors, exception handling, package dependencies and transaction management.
The integration testing process provides a structured way to verify that the packages work together while preserving the database's original state after testing.Overall, the project demonstrates how PL/SQL packages can improve the organization, maintainability, reusability and reliability of an academic database management system.

