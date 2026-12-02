&#x20;Assignment 6: Guarding the Registrar Data – Triggers



\*\*Course:\*\* INSY 8311 – Database Development with PL/SQL

\*\*Student Name:\*\* Teta Linda Rabia

\*\*Student ID:\*\* 29731

\*\*Branch Name:\*\* 29731\_linda\_rabia\_assignment6



\## 1. How the Triggers Work Together

The triggers are designed in layers. The `BEFORE` triggers (Phase 2) validate and format data before it hits the disk. The `AFTER` triggers (Phase 3) handle auditing, cascading updates, and capacity checks. All errors are routed through `trg\_support\_pkg` to ensure consistent error codes.



\## 2. Trigger Firing Order for an INSERT on ENROLLMENTS

When a new enrollment is inserted, the triggers fire in this exact order:

1\. \*\*`trg\_enrollments\_maintenance`\*\* (BEFORE / Statement): Blocks the insert if maintenance mode is on.

2\. \*\*`trg\_enrollments\_before\_insert`\*\* (BEFORE / Row): Checks if the student is Active and if 500-level GPA rules are met.

3\. \*\*`trg\_enrollments\_score`\*\* (BEFORE / Row): Validates the score and calculates the grade.

4\. \*\*`trg\_enrollments\_audit`\*\* (AFTER / Row): Writes the new row to `ENROLLMENT\_AUDIT`.

5\. \*\*`trg\_enrollments\_capacity`\*\* (AFTER / Statement): Checks if the course exceeded max capacity. If it did, the whole statement is rolled back.



\## 3. Answers to README Questions



\*\*Q1: What happened when you tried to put the capacity check inside the BEFORE ROW trigger, and why does the statement-level trigger solve it?\*\*

When I tried to check capacity inside a row-level trigger, I got the \*\*ORA-04091: table ENROLLMENTS is mutating\*\* error. This happens because a row-level trigger cannot query the same table it is currently modifying. A statement-level trigger runs \*after\* the whole `INSERT` statement finishes, so the table is no longer mutating and can safely be queried with a `GROUP BY` and `HAVING` clause.



\*\*Q2: ALTER TRIGGER is a DDL statement. Explain what that means for uncommitted changes.\*\*

Because `ALTER TRIGGER` is DDL, Oracle implicitly issues a `COMMIT` before and after it runs. This means if I had uncommitted `INSERT` or `UPDATE` statements in my session, disabling a trigger would accidentally commit them to the database. This is why trigger management must be kept in a separate script outside of the Go-Live test transaction.



\*\*Q3: Which checks inside your Assignment 5 registrar\_pkg have become redundant?\*\*

The checks for R3 (Student Active), R4 (Course Full), and R11 (GPA too low) are now enforced by the database triggers. I would \*\*keep\*\* them inside the package. If I remove them, the package will attempt an insert, and then fail with an obscure ORA-20xxx error. Keeping them allows the package to reject the enrollment gracefully and return a friendly message to the user, while the triggers remain as a final failsafe against direct SQL tampering.



\## 4. Lessons Learned

\*\[Write 2-3 sentences here about what you learned. E.g., "I learned how triggers can enforce business rules at the database level. I also learned about the mutating table error and how statement-level triggers solve it."]\*



\## 5. Challenges Faced

\*\[Write 2-3 sentences here about what went wrong. E.g., "The biggest challenge was the ORA-04091 mutating table error when trying to check capacity. I had to move that logic to a statement-level trigger. Managing the complex test script also required careful setup."]\*

