Names: BYIRINGIRO FRED 
ID: 20251IMA024
Course: INSY 8311 – Database Development with PL/SQL
Assignment 5: Registrar Module 

2.0 – Packages

01. Project description 

This project organize the Registrar Module into PL/SQL packages. This makes the code easier to manageble, update, and secure. 
It use constants, private procedures, overloading, and error handling.


02. project structure 

1. 01_setup_and_baseline.sql: Creates tables and inserts basic data.
2. 02_reg_constants_pkg.sql: Defines common values such as status codes, grades, and fees.
3. 03_reg_util_pkg.sql: Provides helper functions for course seats and currency formatting.
4. 04_registrar_pkg.sql: Handles student registration, scores, GPA calculations, and session logs.
5. 05_report_pkg.sql: Calculates student tuition fees.
6. 06_integration_test.sql: Tests registration, errors, logging, and transaction rollback.
7. 07_package_management.sql: Manages packages, checks errors, recompiles code, and displays database objects.

03. Design discussion 
The system uses PL/SQL packages to organize code and make it easier to maintain. Constants store common values, procedures manage student registration, and functions calculate grades and tuition fees. 
Exception handling manages errors, while transactions help protect database changes.

04. challenges 
--Understanding PL/SQL packages and triggers.
--Handling errors during program execution.
--Managing student registration rules.
--Calculating tuition fees correctly.
--Understanding COMMIT and ROLLBACK.
--Testing the system and fixing errors.

05. Lessons gained 

- Constants: Keep common values in one place.
- Packages: Organize code and make it easier to maintain.
- Overloading: Use the same procedure name for different types of inputs.
- Encapsulation: Hide internal code from outside users.
- Exception handling: Manage errors properly.
- Transactions: Use `COMMIT` to save changes and `ROLLBACK` to cancel them.
- Session state: Package variables keep their values during a session, even after a rollback.
06. InConclusion

The project shows how PL/SQL packages make the Registrar Module easier to manage, more secure, and more organized. They help automate student registration, calculate grades, manage fees, and handle errors.



