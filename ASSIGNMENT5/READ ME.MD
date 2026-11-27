Name:UMUTONIOWASE Sonia

                   README    



ASSIGNMENT 5: REGISTRAR MODULE 2.0

1. Introduction
In this assignment, I changed the Registrar Module from separate functions and procedures into four packages. The main purpose was to make the system easier to manage, avoid repeating fixed values, and separate public operations from internal operations.
The four packages are:
•	REG_CONSTANTS_PKG
•	REG_UTIL_PKG
•	REGISTRAR_PKG
•	REPORT_PKG
Each package has its own work, but they also depend on each other to perform different tasks.

2. How the Four Packages Depend on Each Other
REG_CONSTANTS_PKG is the main package because it stores the fixed values used in the system, such as grade boundaries, tuition rate, GPA limits, student status and log action names.
REG_UTIL_PKG uses the constants package and provides shared functions such as calculating letter grades, rounding scores, finding student names, checking available seats and formatting money.
REGISTRAR_PKG uses both REG_CONSTANTS_PKG and REG_UTIL_PKG. It handles student enrollment, recording scores, recalculating GPA and managing session information.
REPORT_PKG also uses REG_CONSTANTS_PKG and REG_UTIL_PKG. It handles student tuition, transcripts and course reports.
This structure helps the packages share information and avoid writing the same logic many times.

3. Public and Private Elements
Public elements are declared in the package specification. They can be used by other programs outside the package.
Private elements are written inside the package body. They are only used internally because other programs do not need to access them directly.
REG_CONSTANTS_PKG
Public elements:
•	All constants declared in the package specification.
Private elements:
•	None.
This package has no body because it only stores constant values. It does not contain procedures or functions that need implementation.
REG_UTIL_PKG
Public elements:
•	letter_grade
•	round_score
•	student_name (two versions)
•	seats_left (two versions)
•	format_rwf
These functions are public because other packages need to use them.
Private elements:
•	Any internal helper routines, if used.
REGISTRAR_PKG
Public elements:
•	enroll_student (two versions)
•	record_score
•	recalculate_gpa
•	print_session_summary
•	reset_session
These procedures are public because they are the main operations needed by the registrar system.
Private elements:
•	can_enroll
•	log_action
•	Session counters
•	Session start time
•	Current semester variable
These elements are private because they are only needed inside the registrar package. For example, users should not call the eligibility-checking function directly. The enrollment procedure should handle that work.
REPORT_PKG
Public elements:
•	tuition_for_student
•	tuition_for_credits
•	student_transcript
•	course_report
These are public because other programs and users need to request reports and tuition information.
Private elements:
•	Any internal cursors or helper routines used only inside the package.
They are private because other programs do not need to access the internal reporting process.

4. Answers to README Questions

Question 1: Phase 1
Why does REG_CONSTANTS_PKG have no body, and what would need to be recompiled if the tuition rate changed next year?
The package has no body because it only contains constants. Constants are declared in the specification, and there are no procedures or functions that need implementation.
If the tuition rate changes, I would update the constant in the package specification. Since other packages depend on this package, the dependent packages may need to be recompiled. These include REG_UTIL_PKG, REGISTRAR_PKG and REPORT_PKG.

Question 2: Phase 3
When does the initialization section run, and what happens when the package is called again in the same session or a new session?
The initialization section runs when the package is first used in a database session.
When the package is called again in the same session, the initialization section does not run again. The package keeps its session information.
When a new database session starts and the package is used, the initialization section runs again and the package gets new session information.

My observation: [My observation:
When I called REGISTRAR_PKG for the first time, the initialization section ran and displayed:
registrar_pkg loaded for Fall 2024
When I called the package again in the same session, the initialization message did not appear again. The session start time and session ID remained the same. This shows that the package initialization section runs only once when the package is first used in a session. When a new database session starts, the initialization section runs again.
]

Question 3: Phase 5.1
After ROLLBACK, why did the counters go back to their earlier values or not?
ROLLBACK cancels database changes that have not been committed. However, package counters are stored in memory for the current session, not as database records.
This means ROLLBACK does not automatically reset the package counters. The counters can only be returned to zero by calling reset_session.
In my test, I used reset_session before the rollback, so the counters had already been reset to zero. ROLLBACK was used to undo the database changes made during the integration test.

Question 4: Phase 5.2
Why does changing a package body not force the objects that use the package to be recompiled, while changing its specification can?
The package specification contains the public elements that other programs use, while the package body contains the actual code that performs the work.
When only the body is changed, the public interface remains the same, so other programs can continue using it without normally needing recompilation.
However, when the specification changes, the public interface may also change. This can affect other programs that depend on the package, so they may need to be recompiled.

5. Lessons Learned
During this assignment, I learned:
•	How to create package specifications and package bodies.
•	The difference between public and private elements.
•	How to use constants to avoid repeating fixed values in different packages.
•	How function overloading works with different parameter types.
•	How package variables store information during a session.
•	How the initialization section works.
•	How to use cursors to produce reports.
•	How packages depend on each other.
•	How to check package status and recompile a package.
•	The difference between ROLLBACK and resetting package variables.

6. Challenges Faced
One of the challenges I faced was organizing the functions and procedures into the correct packages and making sure they worked together.
I also faced challenges when testing package dependencies and fixing compilation errors.
During integration testing, some results were different from the expected results because my database already contained additional enrollment records. This affected some enrollment and tuition results.
Another challenge was understanding that ROLLBACK does not reset package counters because package variables are kept in session memory.
These challenges helped me understand how packages work and how important it is to check the database before running tests.

7. Integration Test: Actual Results
Some of my results were different from the expected results in the assignment.
•	P1: The enrollment was rejected because the student already had an enrollment in the course.
•	P10: The GPA remained 3.05 instead of changing from 2.80 to 3.05.
•	P11: Student 1001's tuition was RWF 2,700,000 instead of RWF 2,100,000. Student 1010's tuition was RWF 1,500,000 as expected.
•	P15: After ROLLBACK, the database showed 78 enrollments instead of the expected 75. The test log count was zero.
The differences happened because my database had additional enrollment records before the integration test. I recorded the results I actually obtained instead of changing them to match the expected results.

8. Conclusion
This assignment helped me understand how to organize a database system using packages. I learned how to separate public and private elements, share constants and functions between packages, manage session information and test package dependencies.
Although I faced some challenges during testing, I gained a better understanding of PL/SQL packages and how they make a database system easier to manage.

