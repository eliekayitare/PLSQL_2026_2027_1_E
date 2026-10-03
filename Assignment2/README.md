Section A: SQL Recap (Plain SQL)

Joining employees and courses to departments  creates a Cartesian product because the two child tables lack a direct relationship.Computer Science's numbers as a concrete example: 15 employees × 10 courses would produce 150 joined rows for that department alone, wildly overcounting both sides.

Steps:1.Open a blank SQL worksheet in your database.
      2.Highlight the entire SELECT query.
      3.Click the "Run Statement" play button.
      4.Look at the standard data grid at the bottom of the screen to see the rows and columns

For Sections B, C, and D (Basic PL/SQL Blocks)

Steps:1.Run SET SERVEROUTPUT ON; first so the database is allowed to print text to your screen.
      2.Highlight the entire block of code, starting from DECLARE all the way down to END;.
      3.Click the "Run Statement" play button.
      4.Open the "Script Output" tab at the bottom to read the text messages (like the student's age group or the calculated letter grades).

Section E: Loops 

Steps:1. Make sure your server output is still turned on.
      2.Highlight the entire block of code (these are longer, so make sure you grab the whole thing down to END;).
     3.Click "Run".
    4.Watch the "Script Output" tab as the loop prints out multiple lines one by one, or generates the fully formatted employee report.
 And Note: For E1 Run the select course_id from courses order by course_id; check first that determines whether the loop I wrote  works as is or needs a small fix 
 And for E3 Quick check first select count(*) from students where student_id between 1001 and 1010; If it returns 10, you're safe to run the FOR loop as is If less than 10 then something is wrong 