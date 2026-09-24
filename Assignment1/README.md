## Prerequisites
- Access to the Oracle XEPDB1 database as the `lecturer` user
- The class schema already loaded (STUDENTS, COURSES, ENROLLMENTS, EMPLOYEES, DEPARTMENTS)
- Oracle SQL Developer (or SQL*Plus) installed and connected to XEPDB1
- Git installed, with access to the class repository

## How to get and run this submission

1. Clone the class repository (if you don't already have it locally):
   ```
   git clone <class-repo-url>
   cd <repo-folder>
   ```
2. Fetch and check out this branch:
   ```
   git fetch origin
   git checkout 27855_SINABAJIJE_David_Assignment1
   ```
3. Navigate to the assignment folder:
   ```
   cd Assignment1
   ```
4. Open Oracle SQL Developer and connect to XEPDB1 as the `lecturer` user.
5. Open `27855_SINABAJIJE_David_Assignment1.sql` from this folder in a new SQL worksheet.
6. Run the queries **section by section** (Section A, then B, then C...) rather than the whole script at once — Sections E1–E3 modify data (ALTER TABLE, UPDATE, DELETE), so running them out of order or twice can produce errors or unintended changes.
7. For E3, run the SELECT statement first to review the rows that will be affected, then run the DELETE only after confirming the output looks correct.
8. For E4, after creating the `honor_roll` view, run the final `SELECT * FROM honor_roll;` to confirm it returns the expected students.

