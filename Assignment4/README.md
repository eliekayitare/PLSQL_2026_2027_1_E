 AUCA Registrar Module  Assignment 4

 1. Introduction

This project is about developing the AUCA Registrar Module using PL/SQL. Its main purpose is to help manage some important registrar activities, such as student enrollment, recording marks, calculating GPA, and keeping records of actions performed in the system.

While working on this assignment, I created functions and procedures to handle these activities and applied the business rules provided in the assignment.

2. Project Organization

I organized my work into five SQL files to make the project easier to understand and manage.

The first file, `01_setup_and_baseline.sql`, prepares the database and checks the original data. The second file, `02_functions.sql`, contains the functions used to return information such as student names, grades, averages, and available seats.

The third file, `03_procedures.sql`, contains procedures for student enrollment, score recording, GPA calculation, and logging actions. The fourth file, `04_batch_and_reports.sql`, handles GPA calculations for multiple students and generates course reports.
Finally, `05_registration_day_test.sql` contains the tests used to check whether the module works correctly in different registration situations.

3. How to Run the Project

Before running this project make sure the database already contains  the `Students`,`Enrollments` and `Courses` tables.
To run this project, I used Oracle SQL Developer connected to the lecturer's Oracle database schema.
Open the Assignment4 folder and execute the five SQL files in their numerical order, starting with `01_setup_and_baseline.sql` and ending with 05_registration_day_test.sql.

It is important to follow this order because some procedures depend on functions and database objects created in the earlier files. Also, enable DBMS Output when testing procedures that display messages.

The final registration day test uses ROLLBACK to undo its test changes, allowing the test to be executed again without keeping those changes.

4. Important Design Decisions

One important decision I made was to let fn_can_enroll return "VARCHAR2" instead of "BOOLEAN". I wanted the function to explain why a student can or cannot enroll. 
For example, it can return messages such as OK, STUDENT NOT ACTIVE, or COURSE FULL. A BOOLEAN value would only tell me if a condition is true or false, but it would not explain why enrollment was rejected. That is why I decided to use VARCHAR2.
I also learned that a PL/SQL BOOLEAN function cannot be directly used as a normal result in a SQL SELECT statement in the Oracle environment used for this assignment. Returning "VARCHAR2" allows me to call the function from a SELECT statement and receive a meaningful result.
I used functions mainly to return information or calculate values, while procedures handle operations such as enrolling students, recording scores, and updating GPA.
I also avoided putting COMMIT and ROLLBACK inside the stored functions and procedures because transaction control should remain with the program that calls them.

5. Testing Results

I tested the functions and procedures separately before testing the complete registration process.
For the batch GPA calculation, I first used the default minimum of one graded course. The procedure reported that 48 students had their GPAs changed, while none remained unchanged.

I then tested it again using named notation with `p_min_graded => 3`. This time, no GPAs were changed and five students remained unchanged. This was because their GPAs were already correct after the first calculation.
During the registration day test, I tested seven enrollment requests. One was successful, while six were rejected for different reasons, including duplicate enrollment, low GPA, inactive student, full course, and missing student or course records.
I also tested score recording with valid and invalid scores. The GPA calculation and course reporting procedures worked successfully. The Computer Science report showed 10 courses, 55 active enrollments, and 52 graded enrollments.
I checked the registrar log to confirm that the expected actions were recorded. I also verified that all five functions and seven procedures created for the assignment were valid.
Finally, I executed ROLLBACK to undo the registration day test changes.

6. Challenges Faced

One challenge I faced was that the enrollment records in the original database did not match the number expected in the assignment. The setup script contained 70 enrollment records instead of the expected 75.
I also discovered that two original enrollment records belonging to student 1010 were missing from the database. I restored these two records using the information provided in the setup script so that I could test the GPA calculation correctly.
After the tests and rollback, the database contained 72 enrollment records instead of 75. This difference came from the original setup data and the two restored records.
Another challenge was understanding how cursors and procedures work together, especially when processing several enrollment requests and calculating GPA for multiple students. Testing each part separately helped me understand the process and correct errors.

7. Lessons Learned

Through this assignment, I gained more practical experience with PL/SQL. I became more familiar with creating functions and procedures, using parameters, handling exceptions, and working with cursors.
I also understood why business rules are important in database systems. They help prevent incorrect operations and keep information consistent.
Most importantly, I learned that writing code is not enough. Testing different situations is necessary to confirm that a database system behaves as expected.

8. Tools Used

I used Oracle Database and Oracle SQL Developer to create and test the database objects. I also used Visual Studio Code to organize my project files and Git with GitHub to manage and submit my work.