 Assignment 5 – Registrar Module 2.0

Course Code and Name: INSY 8311 – Database Development with PL/SQL
 
Assignment 5 (Project): Registrar Module 2.0 – Packages
 
Student Name: Umuhoza Chanisse 
 
Student ID: 27769  




 1. Package Dependencies

The Registrar Module 2.0 consists of four packages that work together to manage student enrollment, scores, GPA calculations, 
and academic and financial reports.

 Package 1: REG_CONSTANTS_PKG

This package is the foundation of the module. It stores all shared business-rule values as constants, including grade boundaries, 
score limits, GPA values, tuition rates, status names, and log action names.

Other packages use these constants instead of defining the same values repeatedly.

 Package 2: REG_UTIL_PKG

This package depends on REG_CONSTANTS_PKG.

It provides reusable functions for:

- Calculating letter grades.
- Rounding scores.
- Retrieving student names.
- Calculating available course seats.
- Formatting amounts in RWF.

It provides common functionality that can be reused by the registrar and reporting packages.

 Package 3: REGISTRAR_PKG

This package depends on REG_CONSTANTS_PKG and REG_UTIL_PKG.

It manages:

- Student enrollment.
- Score recording.
- GPA recalculation.
- Registrar activity logging.
- Session statistics.

It uses the shared constants and utility functions to apply the business rules consistently.


 Package 4: REPORT_PKG

This package depends on REG_CONSTANTS_PKG and REG_UTIL_PKG.

It provides:

- Tuition calculations.
- Student transcripts.
- Course reports.

It uses the tuition constant for financial calculations and utility functions for grade calculations, available seats, and currency formatting.

 Dependency Diagram


       REG_CONSTANTS_PKG
          /          \
         v            v
   REG_UTIL_PKG   REGISTRAR_PKG
         \            /
          \          /
           v        v
             REPORT_PKG


The packages are organized to avoid unnecessary repetition and make the module easier to maintain.


 2. Public and Private Elements

Package specifications define the public elements that other programs can access. Package bodies contain implementations and private 
elements that should only be used internally.

 2.1 REG_CONSTANTS_PKG

Public elements:

- All shared business-rule constants.

Private elements:

- None.

Reason: The constants must be accessible to the other packages. A package body is unnecessary because the package only declares constants.

 2.2 REG_UTIL_PKG

Public elements:

- letter_grade
- round_score
- student_name (two overloaded versions)
- seats_left (two overloaded versions)
- format_rwf

Private elements:

- Any internal helper declarations used only by the package implementation.

Reason: These functions are reusable by other packages and therefore belong in the specification. Internal implementation details should remain hidden.

 2.3 REGISTRAR_PKG

Public elements:

- enroll_student (course ID version)
- enroll_student (course code version)
- record_score
- recalculate_gpa
- print_session_summary
- reset_session

Private elements:

- can_enroll
- log_action
- Session counters.
- Session start time.
- Current semester variable.
- Other internal implementation details.

Reason: Other programs need to perform enrollment, record scores, recalculate GPA, and access session summaries. However, eligibility checking 
and logging are internal operations. Hiding them prevents external programs from calling these helper routines directly.

Session variables are also private because they are implementation details managed by the package.

 2.4 REPORT_PKG

Public elements:

- tuition_for_student
- tuition_for_credits
- student_transcript
- course_report

Private elements:

- Internal cursor declarations.
- Any helper routines used only inside the package body.

Reason: These reporting operations are intended to be available to other programs. Internal cursors and helper routines do not need to be 
exposed because external programs only need the final reporting operations.



 3. Answers to README Questions

 Phase 1 – Question 1

explain why this package has no body, and what would have to be recompiled if the tuition rate changed next year.

REG_CONSTANTS_PKG does not need a package body because it only contains constant declarations. These constants can be defined directly in the package specification and accessed by other packages.

If the tuition rate changes next year, the constant in the package specification must be updated. Since the specification is part of the package's public interface, Oracle may invalidate dependent objects that reference it.

Those dependent objects must be recompiled before they can be used successfully. For example, `REPORT_PKG` depends on the tuition constant and would need to be checked and recompiled if invalidated.

 Phase 3 – Question 2

explain when the initialization section runs, and what you observed when you called the package a second time in the same session and then again in a new session. 

The initialization section executes automatically when a package is first referenced in a database session.

In REGISTRAR_PKG, the initialization section:

- Records the session start time using SYSTIMESTAMP.
- Retrieves the current semester from the COURSES table.
- Displays a message indicating that the package has loaded.

The initialization section runs only once per session. Calling the package again in the same session does not initialize it again.

When a new database session is opened, the package is initialized again because package state is maintained separately for each session.

My observation:

When I first called REGISTRAR_PKG in a SQL Developer session, the initialization section executed automatically and displayed:

registrar_pkg loaded for [current semester]

When I called the package again in the same session, the initialization message did not appear again because the package had already been initialized in that session.

When I opened a new database session and called the package again, the initialization section executed again and displayed the loading message.

This demonstrated that package initialization happens only once per session. Each new session has its own package state, including its own session start 
time, current semester variable, and session counters.

 Phase 5 – Question 3

after the ROLLBACK, run print_session_summary again (before reset_session). Explain why the counters did or did not go back to their earlier values.

The session counters do not automatically return to their earlier values after a database ROLLBACK.

This is because package variables maintain session state in memory, whereas ROLLBACK reverses transactional database changes.

For example, the enrollment records and log entries created during the integration test are removed by ROLLBACK. However, the package counters retain 
the values accumulated during the test.

The counters return to zero only when reset_session is executed or when a new session initializes the package again.

 Phase 5 – Question 4

explain why changing a package body does not force the objects that call the package to be recompiled, while changing its specification can. 

A package specification defines the public interface, including the procedures, functions, and constants that other programs can access.

A package body contains the implementation of the public elements and private elements.

When only the package body changes, the public interface remains unchanged. Therefore, dependent programs do not normally need recompilation simply because the implementation has changed.

However, when the package specification changes, its public interface may also change. Oracle can invalidate dependent objects because their references to the package may no longer match the updated specification.

Those dependent objects must then be recompiled before they can be used successfully.



 4. Lessons Learned

Through this assignment, I learned:

1. How to organize related procedures and functions into PL/SQL packages.
2. The difference between package specifications and package bodies.
3. How to control access using public and private elements.
4. How to centralize business rules using a constants package.
5. How to implement overloaded functions with different parameter types.
6. How package variables maintain session-specific information.
7. How package initialization sections execute automatically.
8. How to use explicit cursors and cursor FOR loops in reporting.
9. How to manage package dependencies and recompile packages.
10. How transaction control works independently of package session state.
11. Why packages should not contain COMMIT or ROLLBACK statements when transaction control belongs to the caller.



 5. Challenges Faced

During the development of Registrar Module 2.0, I faced several challenges:

1. Package organization: Moving standalone procedures and functions from Assignment 4 into four packages required careful organization 
to ensure that the correct routines were placed in their respective specifications and bodies.

2. Package dependencies: Ensuring that packages referenced the correct constants and utility functions required attention to compilation order 
and dependencies.

3. Function overloading: Implementing overloaded student_name and seats_left functions required understanding how Oracle identifies the correct 
version based on parameter types and signatures.

4. Private elements: Separating internal helper routines from public procedures was important to prevent external access to implementation details.

5. Session state: Managing counters and understanding why package variables are not reversed by ROLLBACK required understanding the difference 
between session memory and database transactions.

6. Cursor management: Implementing student transcripts and course reports required careful handling of cursor operations and enrollment records.

7. Integration testing: Verifying that the packages worked together while preserving all business rules required testing successful operations, 
rejected operations, reporting functions, and transaction rollback.

8. Package management: Checking compilation status, dependencies, recompiling package bodies, and safely removing obsolete standalone objects 
required careful database object management.



Author: Umuhoza Chanisse
  
Student ID: 27769  
