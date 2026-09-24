README.md

## Prerequisites & Database Configuration
1. Ensure that the **Oracle Database (XE / XEPDB1)** is up and running on your machine.
2. Open **Oracle SQL Developer** and connect to your database with the `lecturer` user (your local system connection).
3. Make sure that the necessary sample schema tables (`STUDENTS`, `COURSES`, `ENROLLMENTS`, `EMPLOYEES`, `DEPARTMENTS`) are created and have records inserted into them.

---

## Assignment Structure & Submitted Files
All assignment files are located within the `Assignment1` folder under your own Git branch:
* `student_id_firstname_lastname_assignment1.sql`: SQL script file with all queries with comments (Sections A to F).
* `student_id_firstname_lastname_assignment1.pdf`: Final verification document about approach, experience, learning, challenges, and improvements to make in the future.
* `README.md`: Guide how to run the SQL script.

---

## How to Execute the SQL Script

### Method 1: Executing Statements Individually (For Verification Purpose)
1. Open **Oracle SQL Developer**.
2. Open the file `Assignment1/student_id_firstname_lastname_assignment1.sql`.
3. Select your connection from the connection dropdown in the top right corner of the worksheet.
4. Highlight or move to a particular line or statement.
5. Execute the line by pressing **`Ctrl + Enter`** or **`Cmd + Enter`** on Mac.
6. See the **Query Result** window for output lines.

### Method 2: Running the Full Script in One Go
1. Open the file `Assignment1/student_id_firstname_lastname_assignment1.sql` in Oracle SQL Developer.
2. Press **`F5`** (or click the **Run Script** icon in the worksheet toolbar).
3. Check the **Script Output** tab at the bottom for query executions, table manipulations, row updates, and view creation confirmation messages.

---

## Important Execution Points
* **E3 DELETE check:** First execute the `SELECT` query to check the affected rows and then execute the `DELETE` query.
* **E4 honor_roll view:** Used `CREATE OR REPLACE VIEW` in order to allow re-execution without object already existing error (`ORA-00955`).
* **D4 Check:** Getting `no rows selected` is fine as all the courses in the dataset have active enrollments.