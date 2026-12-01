# Assignment 5: 

**Student:** Muhirwa Cyusa Brillant  
**Student ID:** 29609  
**Course:** PL/SQL  


## 1. Introduction

The purpose of this assignment was to develop a package-based registrar system using Oracle PL/SQL. The system manages student enrollment, course capacity, scores, GPA recalculation, tuition calculations, reporting, and audit logging.

The assignment was organized into five phases, progressing from reusable functions and procedures to packages, transaction testing, and package management.

## 2. The Four Packages and Their Dependencies

The system contains four packages:

1. `REG_CONSTANTS_PKG`
2. `REG_UTIL_PKG`
3. `REPORT_PKG`
4. `REGISTRAR_PKG`

### 2.1 Package dependency design

The packages separate shared configuration, reusable calculations, reporting, and registration operations.

- **REG_CONSTANTS_PKG:** Provides shared constants, including the tuition rate per credit and the minimum GPA requirement.
- **REG_UTIL_PKG:** Provides reusable utility operations, including checking the number of seats remaining in a course.
- **REPORT_PKG:** Provides reporting and tuition calculations, including `tuition_for_student`.
- **REGISTRAR_PKG:** Coordinates registration operations, score recording, GPA recalculation, session summaries, and session-counter resets.

The dependency design allows other packages to reuse shared values and utilities rather than duplicating calculations.

The actual dependencies can be verified using `USER_DEPENDENCIES`. This view shows recorded dependencies between database objects. The exact dependency relationships should be reported according to the query results from the database.

### 2.2 Public and private elements

**Public elements** are declared in a package specification. They are available to other PL/SQL programs that have the necessary access.

Examples include:

- `REG_CONSTANTS_PKG`: shared constants.
- `REG_UTIL_PKG`: public utility routines, such as `seats_left`.
- `REPORT_PKG`: public reporting routines, such as `tuition_for_student`.
- `REGISTRAR_PKG`: public enrollment overloads, `record_score`, `recalculate_gpa`, `print_session_summary`, and `reset_session`.

**Private elements** are declared only inside a package body. They are implementation details that callers should not invoke directly.

For example, `REGISTRAR_PKG` keeps `can_enroll` private. This routine supports the enrollment process by checking eligibility conditions. Keeping it private prevents external programs from depending directly on internal implementation details.

Package-level session counters and internal helper routines are also implementation details when they are not declared in the public specification.

This separation improves encapsulation, reduces unintended access, and makes the system easier to maintain.

## 3. Phase 1: REG_CONSTANTS_PKG

There’s a question to answer here why the package has no body and 
what it will be recompiled after the tuition rate change next year 
here is the solution: 
The package has no body because it contains 
only constant declaration no executable functions or procedures. If 
the tuition rate change, we will need to update the constant to the 
new amount and recompile the package specification. 

## 4. Phase 2: Package Procedures

This phase introduced procedures for registration-related operations and audit logging.

`pr_log_action` records relevant actions in `REGISTRAR_LOG` using `REGISTRAR_LOG_SEQ`. The registration and score-management procedures use the logging mechanism to maintain an audit trail.

The procedures also validate input and business rules before changing data. For example, score recording must reject invalid scores rather than silently storing them.

An important lesson was that database transaction control belongs to the calling program. The package procedures should not issue `COMMIT` or `ROLLBACK` internally because the caller must be able to control the entire transaction.

## 5. Phase 3: REGISTRAR_PKG, Private Routines, State, and Initialization

### When does the initialization section run?

The initialization section of a package body runs when the package is first instantiated in a database session.

In my implementation, the initialization section displays a message similar to:

`registrar_pkg loaded for Fall 2024`

This message confirms that the package has been initialized in the session.

### What i obbserved when i called the oackage for the second tume

When I called the package a second time in the same database session, the initialization section did not run again. The package remained instantiated in that session, and its package-level counters retained their values.


This demonstrated that package state is associated with a database session rather than shared as one counter value across all sessions.

## 6. Phase 4: Batch Processing and Reports

This phase implemented batch GPA recalculation and reporting.

The batch procedure `pr_recalculate_all_gpas` accepts a minimum number of graded courses and returns the number of students whose GPAs changed and the number whose GPAs remained unchanged.

The course report provides information such as course capacity, seats remaining, the number of graded enrollments, and average scores.

Testing the batch procedure with different minimum graded-course requirements demonstrated how input parameters affect the selection of students for recalculation.

This phase taught me the importance of testing both the default parameter values and explicitly supplied parameter values.

## 7. Phase 5: Integration Testing and Transactions

### 7.1 Enrollment and score validation

The integration test covered successful enrollment and rejection scenarios, including:

- A successful enrollment.
- A student already enrolled in a course.
- A student who does not meet the minimum GPA requirement.
- An inactive student.
- A full course.
- A nonexistent student or course.
- Valid and invalid score recording.

The test also checked course seats remaining, GPA recalculation, tuition calculations, session counters, and the visibility of private routines.

### 7.2 Why did the initial enrollment count differ from the expected value?

The assignment expected 75 enrollment records, but my database initially contained 71. After the test and `ROLLBACK`, the enrollment count returned to 71 and the log count returned to 63.

The difference occurred because the initial database state did not match the expected enrollment baseline. The rollback restored the original transaction state rather than creating the four additional enrollment records needed to reach 75.

Therefore, the important result was that the transaction's database changes were undone and the original counts were restored.

### 7.3 What happens to session counters after ROLLBACK?

After executing `ROLLBACK`, I called `registrar_pkg.print_session_summary` before calling `reset_session`.

The output showed:

- Students enrolled: 0
- Enrollments rejected: 0
- Scores saved: 0
- Scores rejected: 0
- GPAs updated: 0

The output also displayed `registrar_pkg loaded for Fall 2024`, indicating that the package initialization section ran in the session.

Package-level counters are stored in session memory, not in database tables. Therefore, `ROLLBACK` does not directly reset these counters. In a session where the package remains instantiated, the counters retain their accumulated values after rollback.

In my test, all counters were zero because the package had been initialized or its state had been reset before the summary was printed. The zero values were not caused by `ROLLBACK` itself.

This demonstrated the difference between transactional database changes and package state maintained in session memory.

## 8. Phase 5.2: Package Management

The package-management script uses Oracle's data dictionary views to inspect and manage the database objects.

- `USER_OBJECTS` lists package specifications, package bodies, standalone functions, and standalone procedures with their statuses.
- `USER_SOURCE` provides the stored source lines used to count the lines in each package specification and body.
- `USER_DEPENDENCIES` shows recorded dependencies between packages and other schema objects.
- `ALTER PACKAGE registrar_pkg COMPILE BODY` recompiles the registrar package body.

After recompilation, I verified that both the `REGISTRAR_PKG` specification and body had status `VALID`.

The cleanup investigation showed that the old standalone functions and procedures I initially attempted to drop, including `FN_LETTER_GRADE` and `FN_STUDENT_NAME`, did not exist as standalone schema objects. The remaining standalone objects had different names and were preserved because they could belong to other coursework.

This demonstrated why database objects must be identified and their dependencies checked before attempting to drop them.

## 9. Lessons Learned

Throughout the assignment, I learned:

1. **Package organization:** Specifications provide public interfaces, while package bodies contain implementations and private routines.
2. **Encapsulation:** Private routines prevent external programs from depending on internal implementation details.
3. **Code reuse:** Shared constants and utility routines reduce duplicated logic.
4. **Validation:** Business rules must be checked before performing registration and score operations.
5. **Transactions:** `ROLLBACK` reverses database changes made in the transaction but does not reset PL/SQL package variables.
6. **Session state:** Package initialization and package-level variables are associated with database sessions.
7. **Dependency management:** Oracle data dictionary views help identify dependent objects before making changes.
8. **Testing:** Integration tests must verify both successful operations and rejected operations, including boundary cases.

## 10. Challenges Faced

One challenge was ensuring that the enrollment procedure returned the correct rejection reason for each business rule. The validation order matters because a student may violate more than one condition.

Another challenge was interpreting differences between expected and actual test results. For example, the initial enrollment count was 71 rather than the expected 75, so I had to distinguish a database baseline difference from a rollback failure.

I also encountered differences between package session counters and database records. I learned that session counters persist across repeated calls in the same session and are not automatically restored by `ROLLBACK`.

Finally, I learned to inspect `USER_OBJECTS` and `USER_DEPENDENCIES` before recompiling or dropping database objects. This prevented me from treating nonexistent standalone routines as existing objects and helped protect unrelated coursework.

