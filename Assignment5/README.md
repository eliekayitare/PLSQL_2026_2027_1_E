# Assignment 5: Registrar Module 2.0 (Packages)

**Student:** Ikaze Regis | **ID:** 28757
**Course:** INSY 8311 - Database Development with PL/SQL

## How the Packages Depend on Each Other

The Registrar Module 2.0 is organized into four packages with a strict dependency hierarchy:
1. **reg_constants_pkg**: The foundation. It holds all fixed values (grade boundaries, tuition rate, GPA divisor) as constants. It has no dependencies.
2. **reg_util_pkg**: Depends on reg_constants_pkg. It provides shared helper functions (letter grades, seat calculations, name formatting).
3. **registrar_pkg**: Depends on both reg_constants_pkg and reg_util_pkg. It contains the core business logic for enrollment, scoring, and GPA calculation.
4. **report_pkg**: Depends on all three previous packages. It generates the transcripts, tuition statements, and course reports.

## Public vs. Private Elements

*   **Public elements** (in the specification) are those that the outside world needs to call. For example, registrar_pkg.enroll_student is public because the Registrar's Office calls it to enroll a student.
*   **Private elements** (in the body only) are used for internal logic and must be hidden from the outside world. For example, the function `can_enroll` is private because it is only used internally by `enroll_student` to check the business rules. If it were public, a user could call it to check rules without actually enrolling the student, which defeats the purpose. The logging procedure `log_action` is also private because only the package itself should write to the log table.

## README Questions

### Question 1 (Phase 1): Why does `reg_constants_pkg` have no body?
The package `reg_constants_pkg` has no body because it only contains constant definitions. In PL/SQL, a package body is only required when there are procedures or functions that contain executable PL/SQL code. If the tuition rate changed next year, the package specification would need to be updated with the new constant value. Then, any object that depends on `reg_constants_pkg` (like `report_pkg` and `registrar_pkg`) would be marked as `INVALID` and would need to be recompiled to pick up the new value.

### Question 2 (Phase 2): How does Oracle know which version of `student_name` or `seats_left` to run?
Oracle uses a concept called **overloading**. It determines which version of a function to execute based on the number and data types of the parameters passed to it. When I call `student_name(1001)`, Oracle sees one `NUMBER` parameter and runs version 1. When I call `student_name('Alice', 'Smith')`, it sees two `VARCHAR2` parameters and runs version 2. 
Two versions that both take a single `NUMBER` parameter would not work because Oracle would throw a `PLS-00307: too many declarations` error. The compiler would not be able to determine which version to execute, as both signatures would be identical.

### Question 3 (Phase 3): When does the initialization section run?
The initialization section at the end of the `registrar_pkg` body runs exactly **once per session**, the first time the package is referenced. When I ran my test block, the message "registrar_pkg loaded for Fall 2024" appeared. 
When I called the package a second time in the same SQL Developer session, the message did not appear again (the package was already loaded in memory). However, when I opened a new connection (a new session), the package was loaded fresh and the message appeared again.

### Question 4 (Phase 5): Why changing a package body does not force recompilation of dependent objects, while changing the specification does?
When you change a package **body**, you are only changing the internal implementation of the procedures and functions. The public interface (the specification) remains unchanged. Therefore, objects that depend on the package do not need to be recompiled, because they only rely on the specification's signature.
However, if you change the package **specification** (e.g., adding a new parameter to a procedure or changing a return type), the public interface changes. Any object that depends on this package must be recompiled to see the new signature; otherwise, it would still be trying to call the old interface and would fail at runtime.

## Lessons Learned and Challenges Faced

*   **Challenge:** Initially, I had a compilation error `PLS-00204` because I tried to use the SQL aggregate function `avg()` on a local variable inside the `record_score` procedure. I learned that `avg()` can only be used inside a SQL `SELECT` statement, not in a direct PL/SQL assignment. I fixed it by writing a proper `SELECT AVG(score) INTO ...` statement.
*   **Lesson:** I learned how to use package state variables. Unlike standalone procedures, packages can remember values across multiple calls in the same session (like `v_enrolled_count`), which is very useful for generating a session summary.
*   **Lesson:** I learned how to hide internal logic using private functions. By keeping `can_enroll` in the body only, the public interface remains clean and focused on the actions the registrar actually needs to perform.