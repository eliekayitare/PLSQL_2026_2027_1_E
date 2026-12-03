Registrar Module 2.0 Using Oracle PL/SQL Packages
Student Name: CYUSA Salim
Student ID: 29677
Course: PL/SQL Programming
Assignment: Assignment 5 
Academic Year: 2026-2027

Project Overview
This assignment extends the Registrar Management System developed in Assignment 4 by introducing Oracle PL/SQL Packages. The goal is to improve modularity, encapsulation, maintainability, and code reusability by organizing related functionality into logical packages.
The system manages:
•	Students
•	Courses
•	Enrollments
•	GPA Calculations
•	Reporting
•	Utility Functions
•	Registrar Operations

Database Tables Used
STUDENTS
Stores student information.
Important Fields:
•	STUDENT_ID (Primary Key)
•	FIRST_NAME
•	LAST_NAME
•	EMAIL
•	GPA
•	STATUS
COURSES
Stores course information.
Important Fields:
•	COURSE_ID (Primary Key)
•	COURSE_NAME
•	COURSE_CODE
•	CREDITS
•	MAX_STUDENTS
ENROLLMENTS
Stores student course registrations.
Important Fields:
•	ENROLLMENT_ID (Primary Key)
•	STUDENT_ID (Foreign Key)
•	COURSE_ID (Foreign Key)
•	SCORE
•	GRADE
•	STATUS

Package Structure
The solution consists of four main packages.
1. regconstantspkg
Purpose:
Stores constants used throughout the application.
Examples:
•	Grade boundaries
•	GPA limits
•	Tuition constants
•	Status values
Advantages:
•	Eliminates hard-coded values
•	Makes maintenance easier
•	Improves consistency
Why No Package Body?
The package contains only constant declarations.
Since constants are initialized in the package specification, no package body is required.

2. regutilpkg
Purpose:
Provides utility functions used by multiple system components.
Functions:
letter_grade()
Converts numeric scores into letter grades.
Example:
95 -> A
82 -> B
70 -> C
55 -> F
round_score()
Rounds a score to the nearest increment.
student_name()
Returns a student's full name.
Implemented using function overloading.
seats_left()
Calculates remaining seats in a course.
Implemented using function overloading.
format_rwf()
Formats numbers as Rwandan Franc currency values.
Example:
150000 -> RWF 150,000

Function Overloading
Oracle supports multiple functions having the same name when parameter signatures differ.
Examples:
studentname( pstudent_id NUMBER )
studentname( pfirstname VARCHAR2, plast_name VARCHAR2 )
Similarly:
seatsleft( pcourse_id NUMBER )
seatsleft( pcourse_code VARCHAR2 )
Oracle determines which function to execute based on the number and datatype of supplied arguments.

3. registrar_pkg
Purpose:
Contains core registrar business logic.
Private Function
can_enroll()
Determines whether a student is eligible to enroll in a course.
Private Procedure
log_action()
Records actions performed by the package.
Public Procedures
enroll_student()
Registers students into courses.
Implemented using procedure overloading.
record_score()
Stores assessment scores.
recalculate_gpa()
Calculates GPA based on enrollment scores.
printsessionsummary()
Displays package session statistics.
reset_session()
Resets package counters.

Package Variables
The package maintains session-level counters:
genrollsuccess
genrollfailed
gscoreupdates
These variables demonstrate package state management.

Package Initialization
The registrar package contains an initialization section:
BEGIN … END;
The initialization block executes automatically when the package is first referenced during a session.

4. report_pkg
Purpose:
Provides reporting functionality.
student_transcript()
Displays a student's academic transcript.
courseenrollmentreport()
Displays enrollment statistics for a course.
deanlistreport()
Displays students whose GPA exceeds the Dean's List threshold.
system_summary()
Displays overall system statistics.

Integration Testing
The integration testing script demonstrates:
•	Utility function execution
•	Function overloading
•	Procedure overloading
•	Enrollment processing
•	Score recording
•	GPA calculation
•	Reporting functionality
•	Session state management

Package Management
The package management script demonstrates:
•	Package compilation
•	Package recompilation
•	Dependency inspection
•	Validation checking
•	Status verification

Challenges Encountered
Several issues were encountered during development:
Invalid Package Body
Package body compilation errors occurred due to mismatched specifications and implementations.
These issues were resolved by ensuring that:
•	Function signatures matched exactly.
•	Package declarations matched package body definitions.
•	Oracle syntax requirements were followed.
Foreign Key Violations
Enrollment testing generated ORA-02291 errors.
Cause:
Student IDs and Course IDs used in testing did not exist in the parent tables.
Resolution:
Testing should be performed using valid STUDENTID and COURSEID values from the database.
SQL Developer Script Commands
Commands such as:
PROMPT
COLUMN
generated messages inside SQL Developer.
These messages were informational and related to SQL*Plus compatibility rather than package failures.

Benefits of Using Packages
Packages provide several important advantages:
Encapsulation
Public and private components can be separated.
Maintainability
Related code is grouped together.
Reusability
Functions and procedures can be reused across modules.
Performance
Oracle loads packages into memory as a unit, reducing parsing and improving efficiency.
Security
Private functions remain hidden from external users.

Conclusion
This assignment successfully demonstrates the implementation of Oracle PL/SQL Packages within a Registrar Management System. The project illustrates package specifications, package bodies, function overloading, procedure overloading, package variables, initialization sections, reporting modules, and package management techniques.
Using packages significantly improves application organization, maintainability, scalability, and performance compared with standalone procedures and functions. The completed solution provides a strong foundation for future enhancements to the Registrar Management System.

