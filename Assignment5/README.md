\# Assignment 5: Registrar Module 2.0 (Packages)



\*\*Course:\*\* INSY 8311 – Database Development with PL/SQL

\*\*Student Name:\*\* Teta Linda Rabia

\*\*Student ID:\*\* 29731

\*\*Branch Name:\*\* 20657\_linda\_rabia\_assignment5



\---



\## 1. Package Dependencies

The Registrar Module 2.0 is organized into four packages. They depend on each other in the following way:

\*   \*\*`reg\_constants\_pkg`\*\*: This is the foundation. It has no dependencies. It holds all the fixed values.

\*   \*\*`reg\_util\_pkg`\*\*: Depends on `reg\_constants\_pkg`. It provides shared, stateless functions used by the other packages.

\*   \*\*`registrar\_pkg`\*\*: Depends on both `reg\_constants\_pkg` and `reg\_util\_pkg`. It handles the core business logic.

\*   \*\*`report\_pkg`\*\*: Depends on `reg\_constants\_pkg` and `reg\_util\_pkg`. It handles the reporting and tuition calculations.



\## 2. Public vs. Private Elements

In PL/SQL packages, keeping elements private hides them from external users and prevents them from bypassing business rules.



\*   \*\*Public Elements:\*\* In `registrar\_pkg`, routines like `enroll\_student`, `record\_score`, and `recalculate\_gpa` are public because the application or staff needs to call them directly.

\*   \*\*Private Elements:\*\*

&#x20;   \*   \*\*`can\_enroll`\*\*: This function is private (body only) because it is an internal eligibility check. If it were public, a user could bypass the actual insertion logic. Hiding it forces users to go through `enroll\_student`, which enforces all rules and logs the action.

&#x20;   \*   \*\*`log\_action`\*\*: This is private because writing to the `REGISTRAR\_LOG` table should only happen as a side-effect of a valid (or rejected) transaction within the package.

&#x20;   \*   \*\*Session counters\*\*: The variables (`g\_enrolled`, `g\_rejected`, etc.) are private package state. They are hidden so that users cannot artificially inflate or reset the numbers without using the official `reset\_session` procedure.



\## 3. Answers to README Questions



\*\*Q1: Why does `reg\_constants\_pkg` have no body, and what would need to be recompiled if the tuition rate changed?\*\*

The `reg\_constants\_pkg` has no body because it contains only constant declarations (fixed values) and no executable code. A body is only required when there is logic to execute.

If the tuition rate changed, we would change the value of `c\_tuition\_per\_credit` in the specification. Because `report\_pkg` references this constant, Oracle would mark `report\_pkg` as INVALID. It would automatically recompile the next time it is called, ensuring the new tuition rate is applied.



\*\*Q2: When does the initialization section run? What did you observe when you called the package a second time in the same session and then again in a new session?\*\*

The initialization section runs once per session, the very first time the package is referenced. It does not run at compile time, nor does it run on every call.

When called a second time in the same session, the initialization did not run again. The `g\_session\_start` timestamp remained the same, and the counters continued accumulating. When connecting in a new session, the initialization section ran again, resetting the counters to 0 and updating the start time.



\*\*Q3: After the ROLLBACK, you ran `print\_session\_summary`. Explain why the counters did or did not go back to their earlier values.\*\*

The counters did not go back to their earlier values. This is because `ROLLBACK` only undoes changes to the database tables (like `ENROLLMENTS` and `REGISTRAR\_LOG`). The counters are package variables stored in the session's memory (PGA). Memory is not transactional, so `ROLLBACK` has no effect on them.



\*\*Q4: Why does changing a package body not force dependent objects to recompile, while changing its specification can?\*\*

The specification defines the public interface. Dependent objects only care about this interface. If you change only the body, the interface remains the same, so dependent objects don't need to be recompiled. If you change the specification (e.g., changing a parameter or adding a procedure), the interface has changed, so dependent objects must be recompiled so their internal calls match the new interface.



\## 4. Lessons Learned

Throughout this project, I learned how to properly structure PL/SQL code into packages rather than standalone procedures. Packages made the code much cleaner and allowed me to hide internal logic like the logging and eligibility checks. I also learned how package state works, specifically how variables persist across a session but are not affected by database rollbacks. 



\## 5. Challenges Faced

The biggest challenge was not the PL/SQL code itself, but the database and Git infrastructure. My Oracle listener crashed multiple times and I had to manually fix the Windows hosts file and force the listener to use `127.0.0.1`. I also kept getting an `ORA-12541` error in SQL Developer, which I fixed by changing the connection Hostname to `localhost`. Finally, pushing to GitHub was tricky because the browser authentication failed, so I had to generate a Personal Access Token (PAT) and use it in the command line.

