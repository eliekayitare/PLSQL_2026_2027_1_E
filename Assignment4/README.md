# AUCA Registrar Module – PL/SQL Assignment 4

**Student Name:** Yousif AbuAlgasim  
**Student ID:** 27260  
**Course:** Database Development with PL/SQL  
**University:** Adventist University of Central Africa (AUCA)

## Project Description

This assignment is about developing a simple Registrar Module using Oracle PL/SQL. The main purpose was to practise writing functions and procedures that can help manage student registration, course enrollment, scores, and GPA calculations.

I worked on the assignment step by step, starting with the database setup and then moving to functions, procedures, batch processing, and the registration day test.

## Project Files

- `01_setup_and_baseline.sql` – Creates the registrar log table and checks the initial database data.
- `02_functions.sql` – Contains the five functions used in the project.
- `03_procedures.sql` – Contains procedures for enrollment, score recording, logging, and GPA calculation.
- `04_batch_and_reports.sql` – Contains batch GPA processing and course reports.
- `05_registration_day_test.sql` – Runs the final registration day tests.

## How to Run the Project

I used Oracle SQL Developer to write and execute the SQL scripts.

Run the files in this order:

1. `01_setup_and_baseline.sql`
2. `02_functions.sql`
3. `03_procedures.sql`
4. `04_batch_and_reports.sql`
5. `05_registration_day_test.sql`

Make sure the database connection is correct before running the scripts.

## Testing Results

During the final registration day test, I tested seven enrollment requests. The results included successful enrollment and different rejection cases, such as:

- Already enrolled
- GPA too low
- Student not active
- Course full
- Student not found
- Course not found

I also tested four score recording cases and recalculated the GPA for students 1001 and 1010.

The final test showed:

- Student 1001 GPA: 3.80 → 3.57
- Student 1010 GPA: 2.80 → 3.05
- Enrollment count after rollback: 75
- Registrar log count after rollback: 0

## Challenges and Experience

One of the challenges I faced was getting some PL/SQL statements to run correctly in SQL Developer. I also had an issue when I tried to use `SELECT INTO` outside a PL/SQL block.

Another challenge was checking the database after testing because some test operations changed the original data. I had to restore the original records before running the final test again.

This assignment helped me understand how functions and procedures work together, how exceptions can be handled, and how transactions can be controlled using COMMIT and ROLLBACK.

## Conclusion

This assignment gave me practical experience with Oracle PL/SQL. I learned more about database automation, student enrollment validation, score management, GPA calculation, and generating course reports.