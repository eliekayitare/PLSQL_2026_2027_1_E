readme.md report



Assignment 3

&#x20;

branch: 20251IMA036\_29677\_assignment3



Step 1:

* must have oracle database xe already installed
* already have your database set up as the lecturer user.
* connect to your database (lecturer, your password, XEPDB1)



step 2:

* open the class repository
* go to the branch named 20251IMA036\_29677\_assignment3

open the folder named assignment3, inside run the 20251IMA036\_29677\_assignment3.sql file.



**Important notes:**



\--TASK A1: SQL



comment: this query lists students with graded enrollments whose average score is 85 and above, it uses rank() to rank then by average score



number of students returned by query: 28 students.





\-- TASK A2: PL/SQL Fundamentals (no cursors).



comment: used numeric For loop from 101 to 115 for each course, it gets details using select into and calculates fill rate and labels courses using case.



why this approach runs one query per course:

\-this is because the select into inside the for loop, runs once for each course id.

\- the explicit cursor would be more efficient because it can fetch all rows in one single query.





\-- TASK B1:  SQL%ROWCOUNT and SQL%FOUND.



comment: the block updates all graded enrollments in mathematics department and uses a subquery to find the mathematics courses



rollback to stay with the original data while commit would have permanently removed the enrollment.







\-- TASK B2:  SQL%NOTFOUND. 



comment: use delete that removes enrollment matching both student and course and it uses sql%notfound to see when no matching row exists



this code block contains two runs, one for student 1050 course 999 and the second one for student 1050 and 105. run each code separately.



rollback to stay with the original data while commit would have permanently removed the enrollment.



why sql%isopen always returns false? -> this is because we are using implicit cursor because they are opened and closed by oracle not us.





\-- TASK C2: Cursor Attributes.



comment: demonstrate cursor attributes using explicit cursor and fetches top 5 earners and uses %rowcount for numbering and stopping.



why %rowcount after loop is not the number of employees in the table -> we got 6 instead of 5 because %rowcount counts the number of fect we did not the total rows in the table. and we got 6 because we said the loop should exit (stop) when %rowcount >5





\-- TASK E1: One Cursor, Three Reports. 

the code block will run and give an output for the HONOURS, to check other reports, change v\_report variable to any of these: PROBATION, NEW\_INTAKE, INVALID and run them separately.





\-- TASK F1: Score Curve for Introduction to Programming.

rollback to stay with the original data while commit would have permanently removed the enrollment.

rollback;



\--What FOR UPDATE protects against and when locks are released ?

\-- FOR UPDATE locks the selected rows, preventing other sessions from modifying or deleting them until the transaction completes. it prevents lost updates and ensures data consistency during the update process.

\-- The row locks are released when the transaction ends - either by commit or rollback or when the session terminates. for example here it was released by rollback.









