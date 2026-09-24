INSY 8311 – Database Development with PL/SQL

Assignment 1: SQL Mastery

Student Name: Umuhoza Chanisse
Student ID: 27769
Course: INSY 8311 – Database Development with PL/SQL



 Project Description

I created this repository for my Assignment 1 – SQL Mastery for INSY 8311.

In this assignment, I practiced and demonstrated my understanding of different SQL concepts, including:

* Filtering and sorting data
* Expressions and conditional logic
* Aggregate functions
* Grouping and filtering groups
* Table joins
* Subqueries
* Data definition and data manipulation
* Views
* Window functions

I organized my SQL queries into Sections A–F according to the assignment requirements.



 Repository Structure


PLSQL_2026_2027_1_E/
│
├── Assignment1/
│   ├── 27769_chanisse_umuhoza_assignment1.sql
│   └── 27769_chanisse_umuhoza_assignment1.pdf
│
└── README.md

27769_chanisse_umuhoza_assignment1.sql contains all the SQL queries I wrote for the assignment.
27769_chanisse_umuhoza_assignment1.pdf contains my reflection report, where I explain what I learned and the challenges I faced while completing the queries.



 Requirements

To run my SQL queries, I use:

* Oracle Database
* Oracle SQL Developer or SQL*Plus
* The assignment database and its required tables
* The required assignment data

I developed and tested my queries using Oracle Database 11g XE.



 How I Run My SQL Queries

 Step 1: I Open Oracle SQL Developer

I open Oracle SQL Developer and connect to the database containing the assignment tables.

My connection settings are:


Connection: Lecturer
Username: lecturer
Host: localhost
Port: 1521
SID: XE


I use my own database password when connecting. I do not include my password in this repository.



Step 2: I Open My SQL File

In SQL Developer, I go to:

File → Open

Then I open my SQL file:

Assignment1/27769_chanisse_umuhoza_assignment1.sql




 Step 3: I Make Sure the Required Tables Exist

Before running my queries, I make sure that the database contains these tables:


STUDENTS
COURSES
ENROLLMENTS
EMPLOYEES
DEPARTMENTS


My queries depend on these tables and their relationships.



 Step 4: I Run My SQL Queries

I organized my SQL file according to the assignment sections:


SECTION A – Filtering, Sorting, and Expressions
SECTION B – Aggregation and Grouping
SECTION C – Joins
SECTION D – Subqueries
SECTION E – Data Definition and Data Manipulation
SECTION F – Bonus


I can run one SQL statement at a time using Ctrl + Enter in SQL Developer.

If I want to run the SQL file as a script, I use F5 (Run Script).



 The Order I Use to Run the Queries

I follow the assignment order:


A1 → A2 → A3 → A4

B1 → B2 → B3 → B4 → B5

C1 → C2 → C3 → C4 → C5

D1 → D2 → D3 → D4

E1 → E2 → E3 → E4

F1


After running each query, I check the results in the Query Result panel in SQL Developer.



Important Note About Section E

I run the Section E queries carefully because some of them modify my database.

 E1

I add the `advisor_id` column to the `STUDENTS` table and create a foreign key referencing `EMPLOYEES`.

 E2

I increase the salary of employees in the Engineering department by 5%.

 E3

Before I delete any enrollment records, I first run the required `SELECT` statement to confirm which rows will be affected. After checking the results, I run the `DELETE` statement.

 E4

I create the `honor_roll view and then check it using:

sql
SELECT * FROM honor_roll;




 How I Verify My Results

After running each query, I check the output in SQL Developer to make sure that my results match the requirements of the assignment.

For example, after creating the honor_roll view in E4, I use:

sql
SELECT * FROM honor_roll;


To check the new `advisor_id` column that I added in E1, I use:

sql
DESC students;


To check the updated Engineering salaries from E2, I use:

sql
SELECT first_name,
       last_name,
       department,
       salary
FROM employees
WHERE department = 'Engineering';




 My Reflection Report

I included a PDF reflection report in the Assignment1 folder.

In the reflection, I explain:

* What each query was asking me to do
* How I solved each query
* The SQL concepts I used
* The challenges I faced
* What I learned
* What I would practice more if I had additional time

The reflection report is:


27769_chanisse_umuhoza_assignment1.pdf




 Author

 Umuhoza Chanisse
 Student ID: 27769
 INSY 8311 – Database Development with PL/SQL
