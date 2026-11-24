# Assignment 5 – Registrar Module 2.0


## 1. Project Overview

Registrar Module 2.0 is a database application developed with PL/SQL to help manage student course registration and academic records. It handles important registrar activities such as enrolling students in courses, checking whether enrollment is allowed, recording scores, calculating GPA, preparing tuition information, and generating reports.


The main purpose of this project was to improve the earlier Registrar Module from Assignment 4. Instead of keeping many separate procedures and functions, related routines were organized into packages. This makes the code easier to find, reuse, maintain, and control. The project also centralizes fixed rules, hides routines that should only be used internally, and provides a session summary of registrar activities.


## 2. Project Phases

### Phase 0 – Setup and SQL Baseline

This phase prepared the database objects needed by the module, including the `REGISTRAR_LOG` table and its sequence when they were not already present. I also ran baseline SQL queries to check tuition for selected students, grade distribution in Computer Science courses, and existing standalone functions and procedures.


The baseline results were important because they gave me a point of comparison for later package testing. The log table is used to keep a record of activities such as enrollments, rejected requests, score changes, and GPA updates.


### Phase 1 – Constants Package (`reg_constants_pkg`)

This package stores the fixed values used throughout the Registrar Module, including grade boundaries, score limits, score rounding step, GPA calculation values, the minimum GPA for 500-level courses, tuition per credit, status values, and log action names.


Keeping these values in one place avoids repeating the same numbers and text in different packages. If a rule changes, the value can be updated centrally instead of searching through multiple package bodies for the same value.


### Phase 2 – Utility Package (`reg_util_pkg`)

This package contains shared functions that other parts of the module can reuse. It calculates letter grades, rounds scores, returns student names, checks available seats in a course, and formats amounts in Rwandan francs.


It also demonstrates **overloading**, where a function can have more than one version. For example, a student name can be obtained using a student ID or created from a first name and last name. Available seats can also be checked using a course ID or course code. The course-code version uses the course-ID version to avoid repeating the same calculation.


These utility functions help keep the main registrar and report packages simpler and more consistent.


### Phase 3 – Registrar Package (`registrar_pkg`)

This is the main package responsible for registrar operations. It allows a student to be enrolled using either a course ID or a course code, records scores, and recalculates GPA when graded scores are available.


Before enrolling, the module checks the rules in order. It checks that the student exists and is Active, that the course exists, that the student is not already enrolled, that the course has space, and that the student meets the GPA requirement for a 500-level course. When a request is rejected, the package returns a message explaining the reason.


The package also has private helper routines for checking eligibility and recording log entries. It maintains session counters for successful enrollments, rejected enrollments, saved scores, rejected scores, and GPA updates. The initialization section records when the package session starts and reads the semester used in enrollment messages.


### Phase 4 – Report Package (`report_pkg`)

This package handles tuition calculations and reporting. It calculates tuition for a student based on their Active enrollments and the credit rate, and it can calculate tuition for a given number of credits.


It also provides a student transcript showing course details, credits, scores, grades, GPA, total credits, and tuition. Its course report displays course information, available seats, and grade distribution. The report routines use cursors to retrieve and process records from the database.


### Phase 5 – Integration Testing and Package Management

This phase checks whether the packages work together and whether they still follow the registrar rules. The integration test covers successful enrollment, different enrollment rejection reasons, available seats, score validation and rounding, GPA recalculation, tuition calculations, session counters, and resetting the counters.


The tests also check that internal routines cannot be called directly from outside the package, and that the test changes are rolled back so the database returns to its original state. Package management checks the package status, source lines, dependencies, recompilation, and removal of the old standalone routines when they are no longer needed.


## 3. Main Features

- **Student enrollment:** enroll a student using a course ID or course code.
- **Enrollment validation:** check student status, duplicate enrollment, course capacity, course existence, and the GPA requirement for higher-level courses.
- **Score recording:** validate scores, round them to the required half-point step, and assign letter grades.
- **GPA calculation:** calculate and update GPA from graded courses while following the assignment's GPA rules.
- **Activity logging:** record enrollment, rejection, score, and GPA-related actions in `REGISTRAR_LOG`.
- **Session summary:** view counts of enrollments, rejected enrollments, scores saved, scores rejected, and GPA updates during the current package session.
- **Tuition calculation:** calculate tuition using Active enrollments and the set rate per credit.
- **Student transcript:** display a student's course and academic information, including GPA and tuition.
- **Course report:** display course information, available seats, and grade distribution.
- **Reusable functions:** share calculations and formatting through the utility package instead of duplicating code.


## 4. Package Structure and How the Packages Work Together


The module is divided into four packages, each with a specific responsibility:


1. **`reg_constants_pkg` – Shared rules and values.** It provides the fixed values used by the other packages, such as score limits, grade boundaries, tuition rate, and status/action names.
2. **`reg_util_pkg` – Reusable calculations.** It uses the constants package and provides functions that can be reused by the registrar and report packages.
3. **`registrar_pkg` – Registration and academic operations.** It uses the constants and utility packages to validate enrollment, record scores, calculate GPA, log actions, and track session activity.
4. **`report_pkg` – Tuition and reports.** It uses the constants and utility functions to calculate tuition and format report information, then retrieves the necessary records to display transcripts and course reports.


The package structure reduces repetition and separates responsibilities. For example, the registrar package does not need to implement score rounding or letter-grade calculation itself because those functions are available in the utility package. The report package can use the same shared functions, which helps results remain consistent.


### Public and Private Elements

**Public elements** are declared in the package specification. They are the routines other code is allowed to call, such as enrollment, score recording, GPA recalculation, tuition functions, transcript reporting, and course reporting.


**Private elements** are declared only inside the package body. They are intended for internal use and cannot be called directly from outside the package. In this project, the enrollment eligibility check and log-writing routine are private because they are helper routines that support the package's public operations. Session counters and the stored session information are also kept private so external code cannot directly change them.


This separation makes the package interface clearer and reduces the chance that other programs use internal routines in an unintended way.


## 5. Testing and Verification

The module was checked using baseline queries and integration tests. The tests were designed to verify both accepted operations and situations where the module should reject a request.


Examples of checks include:

- enrolling a student who meets the rules;
- rejecting duplicate enrollment and inactive students;
- rejecting enrollment when a course is full, a course does not exist, or the student does not meet the GPA requirement;
- checking available seats using both a course ID and course code;
- recording a valid score and checking the rounded score and grade;
- rejecting an invalid score;
- recalculating GPA and comparing the result;
- comparing tuition calculations with the baseline query;
- checking session counters and resetting them;
- confirming private routines are not accessible from outside the package;
- rolling back the integration-test changes and checking that the enrollment count returns to 75 and that the test log entries are removed.


The baseline and integration test are useful because they help verify that the packages produce the expected results and that test data changes do not remain in the database after the test transaction is rolled back.


## 6. Challenges I Faced

One challenge was organizing the code into packages without losing the logic that had worked in the earlier standalone routines. I needed to understand which routines should be public and which should stay private, and how one package could use functions from another package.


Another challenge was understanding how overloaded functions work. Functions such as `student_name` and `seats_left` have different versions, and Oracle uses the supplied parameter types and number of parameters to determine which version to call.


Testing was also important because a package can compile but still produce incorrect results when its routines are used together. Comparing the package results with the baseline queries and testing rejection cases helped me check the logic instead of relying only on compilation success.


## 7. Lessons Learned

Through this project, I learned how PL/SQL packages can group related functions and procedures into a more organized structure. I learned the difference between a package specification and a package body, and how public and private routines control what can be accessed from outside.


I also practiced using constants packages, overloaded functions, package variables, initialization sections, cursors, loops, parameters, exception handling, and SQL queries to verify results. I gained a better understanding of how packages depend on one another and why testing the whole module is important, not only testing each routine separately.


## 8. What I Would Improve With More Time

If I had more time, I would improve the module in several ways:


- **Build a user interface:** create a simple web or desktop interface for registrar staff so they can enroll students, enter scores, and view reports without writing SQL commands.
- **Improve input validation and feedback:** provide clearer messages for incorrect IDs, missing information, invalid input, and unexpected errors.
- **Strengthen enrollment handling:** improve how enrollment IDs are generated and handle simultaneous requests safely so two users cannot accidentally create conflicting enrollment records or exceed course capacity.
- **Add more security:** create database roles and permissions for different users, such as registrar staff and report-only users, so users can access only the operations they need.
- **Expand reporting:** add reports for a semester, department, student status, outstanding tuition, and enrollment trends, with options to export reports for printing or sharing.
- **Improve audit information:** make activity logs more detailed and easier for authorized staff to review, including the reason for rejected operations and when they happened.
- **Add more automated tests:** test edge cases and repeated or simultaneous operations, and run the tests automatically after package changes.
- **Improve performance for larger data:** review queries and add appropriate indexes if the database grows, so reports and enrollment checks remain efficient.

These improvements would help move the project from a working PL/SQL module toward a more complete and secure registrar application that could be easier for staff to use and maintain.


## 9. Conclusion

Registrar Module 2.0 reorganizes the registrar functionality into four PL/SQL packages with clearer responsibilities and shared rules. The packages support enrollment, score and GPA operations, tuition calculation, reporting, logging, and session tracking. The integration tests help verify the behavior of the module and check that temporary test changes are rolled back. This project helped me practice package design, reuse, validation, reporting, and testing in PL/SQL, while also showing areas that could be improved in a future version.
