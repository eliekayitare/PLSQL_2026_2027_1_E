Course: INSY 8311 – Database Development with PL/SQL
Assignment: Assignment 2 – PL/SQL Fundamentals
Student:UMUTONIWASE Sonia
Student ID: 20251IMA013

Read Me
Introduction
This assignment helped me practice more about PL/SQL using the database tables provided for the course. I worked with variables, %TYPE, %ROWTYPE, SELECT INTO, IF/ELSIF/ELSE, CASE statements, loops, cursors and DBMS_OUTPUT.

Approach

I started by reviewing the tables and data in my XEPDB1 database. I first completed the SQL recap questions and then worked through the PL/SQL sections step by step.
For the PL/SQL questions, I tested each block in Oracle SQL Developer and checked the output before moving to the next question. I used the required PL/SQL techniques such as variables, conditions, CASE statements, basic LOOP, WHILE loop and FOR loop.
For the employee and department questions, I used SQL queries inside the PL/SQL blocks to get the required information instead of hardcoding the results.

What I learned

From this assignment, I learned how PL/SQL can be used together with SQL to process database information.

I improved my understanding of variables, %TYPE and I found out that it used to get the same data type as the table column, %ROWTYPE it is used to make one variable hold an entire row from a table, IF/ELSIF/ELSE is use for multiple condition but only if the first is executed, CASE statements is a way of choosing what you need to do depends on the condition or values and different types of loops such as for loop and while loop. 

I also learned how a cursor can be used to process employees one by one and how DBMS_OUTPUT.PUT_LINE can be used to display results.

Challenge I faced

Working from SQL to PL/SQL was somehow difficult because I had to learn new keywords and understand how and when to use them. However, I tried my best to debug the errors because I faced many errors while doing this assignment, but I managed to complete it. It also took me a long time to finish because I kept coming across new things, and they challenged me.

One challenge I faced was in D1. The assignment required enrollment ID 5, but that ID was not available in my database. When I tested it, I got a "no data found" error. I checked the enrollment records and found that the IDs in my database were different. I then used an existing enrollment ID temporarily to test and understand the logic.
Another challenge happened in E1. Some of the tuition values appeared as ######## in the output. I first thought there was a calculation problem, but I found that it was only a display/formatting issue because the number was too large for the selected column width. The loop and calculations were still working.

Conclusion

This assignment helped me understand PL/SQL and its keywords not only in theory but also in practice. I had many questions while working on the assignment, but because most of the tasks were practical, I was able to understand the concepts better. I also learned how to adapt from SQL to PL/SQL by using different variables and keywords such as CASE statements, LOOP, IF/ELSIF/ELSE, cursors, and DBMS_OUTPUT.PUT_LINE. These concepts helped me understand how PL/SQL works and how to display results from a PL/SQL block. Overall, this assignment was challenging and took time, but it helped me improve my practical understanding of PL/SQL and my ability to debug errors.




