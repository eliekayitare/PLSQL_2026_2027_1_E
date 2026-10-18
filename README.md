# INSY 8311 – Assignment 3: Cursors and Advanced Data Processing

**Students:** KAVUMBAGU Kenny David (28373) and Dushime Thecle Ragouel Adouel (27719)  
**Branch:** `28373_27719_assignment3`  
**Database:** Oracle Database / PL/SQL  
**Schema:** `lecturer` in `XEPDB1`

## Project Overview

This assignment demonstrates the use of cursors and advanced data-processing techniques in PL/SQL. The tasks cover SQL queries, cursor attributes, explicit and parameterized cursors, nested cursors, reference cursors, and controlled updates.

## Files in This Folder

| File | Description |
|---|---|
| `28373_27719_assignment3.sql` | SQL and PL/SQL solutions for the assignment tasks. |
| `28373_27719_assignment3.pdf` | Assignment report, including explanations and spaces or screenshots showing the results. |
| `README.md` | Project overview and instructions for running the SQL script. |

*If the filenames in your folder differ, use the actual filenames provided with your submission.*

## Requirements

- Oracle Database XE or another compatible Oracle Database installation.
- Oracle SQL Developer.
- The assignment tables and sample data created according to the course installation guide.
- Access to the `lecturer` schema in the `XEPDB1` service.

## Running the SQL Script

1. Start Oracle Database and open SQL Developer.
2. Connect using the `lecturer` account and the database service configured for your installation. For a local setup, the connection commonly uses host `localhost`, port `1521`, and service name `XEPDB1`.
3. Open the assignment `.sql` file in SQL Developer.
4. Confirm that the correct database connection is selected for the worksheet.
5. Run the script with **F5 (Run Script)** so that PL/SQL output and script commands are processed together.
6. View printed messages in the **Script Output** panel. If output is missing, make sure server output is enabled in the script or connection.
7. To execute a single task, select that task's complete PL/SQL block, including its final `/`, and run the selection with F5.

## Topics Demonstrated

The assignment tasks use techniques such as:

- Aggregate queries with `GROUP BY` and `HAVING`.
- Ranking query results with `RANK()`.
- PL/SQL loops, conditional statements, and variables based on column types.
- SQL cursor attributes, including `%FOUND`, `%NOTFOUND`, `%ROWCOUNT`, and `%ISOPEN`.
- Explicit cursors with `OPEN`, `FETCH`, and `CLOSE`.
- Cursor `FOR` loops and parameterized cursors.
- Nested cursors for processing related records.
- `SYS_REFCURSOR` for flexible query results.
- `FOR UPDATE` and `WHERE CURRENT OF` for cursor-based updates.
- Transaction handling with `ROLLBACK`.

## Important Notes

- Ensure that the required tables and sample data exist before running the assignment.
- Output depends on the actual data and identifiers in your database. If a task reports that a student or course was not found, verify that the IDs in the script match the IDs in your tables.
- Some tasks may modify records temporarily and then use `ROLLBACK`. Review each task's comments before changing transaction commands.
- Run the tasks in the order specified in the assignment brief, especially where later tasks depend on the same database setup.
- Do not assume the expected output will match if your database contains different sample data.

## Learning Outcomes

By completing this assignment, we practise using PL/SQL to retrieve and process multiple records, control program flow, inspect cursor status, handle query results, and update data safely within a transaction.

---

**Prepared by:**  
KAVUMBAGU Kenny David — 28373  
Dushime Thecle Ragouel Adouel — 27719
