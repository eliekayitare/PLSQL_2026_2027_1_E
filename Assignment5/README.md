 Assignment 5 – Registrar Module 2.0

Course: INSY 8311 – Database Development with PL/SQL

 1. Introduction

The aim of this assignment was to organize the Registrar Module into four PL/SQL packages instead of using separate procedures and functions.

The four packages are:

- `reg_constants_pkg` – stores important constants.
- `reg_util_pkg` – contains reusable functions.
- `registrar_pkg` – manages student enrollment, scores and GPA.
- `report_pkg` – handles reports and tuition calculations.

 2. Package Dependencies

The packages use each other to avoid repeating code. The constants package provides values used by the other packages. The utility package provides functions used by the registrar and report packages.

 3. Public and Private Elements

Public procedures and functions are declared in the package specification so they can be accessed from outside the package.

Private routines are written inside the package body. They are only used internally. For example, `can_enroll` and `log_action` are private in `registrar_pkg`.

 4. Answers to README Questions

Question 1: Why does the constants package have no body?

It has no body because it only contains constant declarations and does not need procedures or functions to be implemented. If the tuition rate changes, the constant in the specification must be updated, and dependent packages may need recompilation.

Question 2: When does package initialization run?

The initialization section runs when the package is first used in a database session.

My observation: Add what happened when you called the package again in the same session and in a new session.

Question 3: What happens to counters after ROLLBACK?

Rollback reverses database changes, but it does not automatically reset package variables. The `reset_session` procedure is used to return the counters to zero.

My observation: Add the actual output from the summary after rollback.

Question 4: Why does changing the package body not require recompiling dependent objects?

Changing the body does not change the public interface. Changing the specification can affect other objects that depend on it, so they may need recompilation.

 5. Testing and Results

All four packages compiled successfully.

I tested enrollment, duplicate enrollment, student eligibility, course capacity, score recording, GPA calculation, tuition and session counters.

The integration test also included rollback to restore the database after testing.

 6. Challenges and Lessons Learned

My biggest challenge was understanding how to organize procedures and functions into packages, especially the difference between package specifications and package bodies.

I learned how to create packages, use constants, overload functions, manage public and private routines, and test package operations.

 7. Conclusion

This assignment helped me understand how PL/SQL packages organize database programs and make them easier to manage and reuse.