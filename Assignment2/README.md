


# PL/SQL Assignment 2 — Database Development



\*\*Student Name:\*\* Diamant Anthony ONDO ABESSOLO  

\*\*Student ID:\*\* 26237  

\*\*Course:\*\* Database Development with  PL/SQL

\*\*Repository:\*\* \[PLSQL\_2026\_2027\_1\_E](https://github.com/eliekayitare/PLSQL\_2026\_2027\_1\_E)  

\*\*Branch:\*\* `26237\_diamant\_anthony\_ondo\_abessolo\_assignment2`


This repository contains my submission for PL/SQL Assignment 2. The main goal of this assignment was to write clean PL/SQL blocks and SQL queries to solve real database problems involving student enrollments, course capacities, and employee payroll data.



Everything was developed and tested using Oracle SQL Developer, and all task outputs were captured for the final report.


In this folder you'll find my submission for PL/SQL Assignment 2. The main goal of this assignment was to write clean PL/SQL blocks and SQL queries to solve real database problems involving student enrollments, course capacities, and employee payroll data.

Everything was developed and tested using Oracle SQL Developer and all task outputs were captured for the final report

Also files in this folder:
README.md is the documentation file that explains the setup, structure and lessons I learnt throughout this work

26237\_diamant\_anthony\_ondo\_abessolo\_assignment2.sql which is the main sql  script with all blocks from Section A to G

26237\_diamant\_anthony\_ondo\_abessolo\_assignment2.pdf is the compiled pdf report that contains the code execution and execution screenshots



The setup and how to run the code

Clone the repository and switch to my working branch:
git clone \[https://github.com/eliekayitare/PLSQL\_2026\_2027\_1\_E.git](https://github.com/eliekayitare/PLSQL\_2026\_2027\_1\_E.git)

cd PLSQL\_2026\_2027\_1\_E

git checkout 26237\_diamant\_anthony\_ondo\_abessolo\_assignment2 


Open Oracle SQL Developer and load the .sql script from the Assignment2 directory.



Make sure server output is enabled so you can see the results printed by DBMS\_OUTPUT:
SET SERVEROUTPUT ON;

Then execute the blocks by pressing F5 key


Lessons and Challenges I faced throughout my work:
Dealing with missing records (ORA-01403): In fact, early on, querying an enrollment\_id that didn't exist crashed the block with ORA-01403: no data found. I fixed this by adding EXCEPTION WHEN NO\_DATA\_FOUND THEN handlers so the script fails gracefully instead of crashing completely

Missing output in SQL Developer: I was uunning PL/SQL blocks without seeing any printed text was confusing at first. I realized SET SERVEROUTPUT ON; needs to be run in the session or the DBMS Output panel must be manually opened


The SQL vs PL/SQL Efficiency (Section G): Comparing the WHILE loop in E2 with the single SQL query in G1 showed why plain SQL is almost always better for pure data summaries. Plain SQL lets Oracle handle everything in set memory without switching context back and forth between the SQL engine and the PL/SQL engine. PL/SQL is better suited when you need custom row-by-row logic or step-by-step reporting

Date arithmetic for tenure: Calculating exact years worked using MONTHS\_BETWEEN(SYSDATE, hire\_date) / 12 was much cleaner and more accurate than trying to manually subtract dates or deal with leap year differences













