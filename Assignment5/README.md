1. Project title and introduction
Title: Registrar Module 2.0 – PL/SQL Packages


The Registrar Module 2.0 is a university academic management system built with Oracle PL/SQL packages. It handles core registrar operations: registering students for courses,
 recording their scores, calculating and updating GPA, working out tuition fees, and generating transcripts and course reports. A module like this matters because it keeps academic records consistent and efficient while enforcing institutional rules automatically,
 such as confirming that a student is active,
  that a course still has available seats, and that the student meets the required GPA before enrolling. Beyond the university scenario, the assignment shows how PL/SQL packages support well-organized database programming.
   Related procedures and functions are grouped into packages, public interfaces are kept separate from private implementation details, shared constants and utility functions are reused instead of duplicated, dependencies between packages are managed carefully, and the packages are tested together to confirm they work as one integrated system.

   2. Project Structure
Explain the purpose of the seven SQL scripts

01_setup_and_baseline.sql  
    	Creates the required logging table and sequence if they do not exist. Displays baseline tuition, grade distribution, and existing database routines.

02_reg_constants_pkg.sql
        Defines shared constants for grading, GPA, tuition, statuses, and logging actions.

03_reg_util_pkg.sql
        Implements reusable utility functions for grading, score rounding, student names, available seats, and currency formatting.

04_registrar_pkg.sql
        Implements student enrollment, score recording, GPA recalculation, logging, and session management.

05_report_pkg.sql
        Provides tuition calculations, student transcripts, and course reports.

06_integration_test.sql
        Tests the interaction between packages, including successful operations, rejected operations, and rollback.

07_package_management.sql
        Displays package information, dependencies, recompiles the registrar package, and removes replaced standalone routines.

  3. Package Architecture and Dependencies      
     Stores shared business rules and constants.
     Provides reusable utility functions
    Manages registration, scores, GPA, and session operations.
    Generates tuition calculations, transcripts, and course reports.

 4. Public and Private Package Elements

    Public elements: Declared in package specifications and accessible to external programs.

    Private elements: Declared inside package bodies and accessible only within their respective packages

5. Answers to Assignment Questions

Phase 1 — Question 1
Why does the constants package have no body? What happens when tuition changes?


- The package contains declarations of constants, not executable routines.
- Therefore, a package body is unnecessary.
- Tuition is stored centrally as a constant.
- Changing the tuition value requires updating the specification and recompiling it.
- Dependent packages may need recompilation because their referenced specification changed.
Phase 3 — Question 2
Explain package initialization and session behavior.


- Package initialization runs when the package is first instantiated in a database session.
- Session counters start at zero.
- The session start time is initialized.
- The current semester is loaded.
- Repeated calls in the same session retain package state.
- A new database session creates a fresh package instance.
- reset_session resets the counters without ending the database session.
Phase 5 — Question 3
Why do package counters remain after ROLLBACK?


- Database transactions and PL/SQL package variables are different.
- ROLLBACK reverses transactional database changes.
- Package variables are session memory, not transactional table data.
- Therefore, counters are not automatically restored by rollback.
- The session summary can still show activity after database changes have been rolled back.
Package Management — Question 4
What is the difference between changing a package body and changing its specification?


- The specification defines the public interface.
- The body contains the implementation.
- Changing only the body normally does not invalidate dependent programs that rely on the unchanged specification.
- Changing the specification can invalidate dependent objects because the public interface may have changed.
- Recompilation may be necessary.

7. Lessons Learned

1. How package specifications and bodies organize PL/SQL programs.
2. How constants reduce duplicated business rules.
3. How overloaded functions support different input types.
4. How cursors retrieve and process database records.
5. How package dependencies affect compilation.
6. How transactions and session state behave differently.
7. How integration testing verifies multiple database components together.
8. Challenges Encountered
You can discuss the actual difficulties you experienced:
- Displaying DBMS_OUTPUT messages in SQL Developer.
- Handling Oracle's identifier-length restriction.
- Managing dependencies between old standalone routines.
- Recompiling packages and checking their validity.
- Verifying database rollback separately from package session counters.

9. Conclution 

In conclusion, this assignment produced a working Registrar Module 2.0 in Oracle PL/SQL. It covers course registration, score recording, GPA recalculation, tuition calculation, and the generation of transcripts and course reports. The four packages are layered so that each has a clear role. REG_CONSTANTS_PKG holds the shared business constants and depends on nothing else. REG_UTIL_PKG builds on it with reusable functions for grading, rounding, names, and available seats. REGISTRAR_PKG and REPORT_PKG then draw on both to handle enrollment, scoring, and GPA updates on one side and tuition, transcripts, and reports on the other. Because the dependencies run in one direction, the packages compile in a predictable order and can be tested together as one system.

Package-based programming makes this design easier to manage. Grouping related code keeps the project organized, shared constants and utilities are written once and reused instead of repeated, and a rule such as a grading scale or a GPA threshold can be changed in one place without rewriting every procedure that uses it. Through this work, I learned how to separate a package's public specification from its private body, how to plan dependencies and compilation order, and how to test packages as a connected whole. Together these skills make PL/SQL code more maintainable and closer to what a real database application needs.