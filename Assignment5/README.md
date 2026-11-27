Names: IRADUKUNDA Pacifique
ID: 29752


## Readme Questions

README question 1: explain why this package has no body, and what would have to be
recompiled if the tuition rate changed next year.

Answer: REG_CONSTANTS_PKG has no body because it only stores constants and has no procedures or functions to implement.

If the tuition rate changes, I would update the constant in its specification and recompile it. I would then check and 

recompile any dependent packages that become invalid.

README question 2: explain when the initialization section runs, and what you observed when
you called the package a second time in the same session and then again in a new session.

Answer: The initialization section runs automatically the first time a package is referenced in a database session. When I 

called the package again in the same session, the initialization section did not run again. In a new session, it ran again 

because package state is created separately for each session.

README question 3: after the ROLLBACK, run print_session_summary again (beforereset_session). 
Explain why the counters did or did not go back to their earlier values.

Answer: After ROLLBACK, the counters did not return to their earlier values because package variables are stored in 

memory, not in database tables. ROLLBACK only reverses database changes, not PL/SQL package state. The counters therefore 

remained at their last values until reset_session was called.

README question 4: explain why changing a package body does not force the objects that call

the package to be recompiled, while changing its specification can.

Answer: Changing a package body does not affect other objects because its public interface remains unchanged. However, 

changing the package specification can affect dependent objects because it changes the public declarations they rely on. 

Therefore, Oracle may invalidate those objects and require recompilation.


## 1. Package Dependencies

The four packages work together to manage registration and reporting.

REG_CONSTANTS_PKG: Stores common values such as grade limits, GPA rules, and tuition rates.

REG_UTIL_PKG: Provides reusable functions for grades, score rounding, student names, and available seats. It uses constants from REG_CONSTANTS_PKG.

REGISTRAR_PKG: Handles student enrollment, score recording, and GPA calculation. It uses the constants and utility functions.

REPORT_PKG: Generates transcripts, course reports, and tuition information. It uses utility functions for grades, seats, and currency formatting.

This organization reduces repeated code and makes the system easier to maintain.

#2.Public and Private Elements

Public elements: These are declared in package specifications and can be accessed by other packages. Examples include enroll_student, record_score, letter_grade, seats_left, and student_transcript.

Private elements: These are declared only inside package bodies. Examples include can_enroll, log_action, and session variables in REGISTRAR_PKG. They are private because they support internal operations and should not be accessed directly from outside.