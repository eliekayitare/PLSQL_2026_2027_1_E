INSY 8311-DATABASE DEVELOPMENT WITH PL/SQL

A1   the number of students the query returned is 
      28 students returned by the query 

A2     This approach runs one per course because the For loop processes each course 
       ID individually from 101 to 115 and the SELECT into statements are executed during each iteration .
       and aparameterized cursor would perform the same type of work more efficiently and it can process the course row
       as a result set instead of repeatedly running separate queries for each course 

B1   This block uses SQL%FOUND and SQL%ROWCOUNT to report how many graded Mathematics enrollments were marked 
     as completed with a single UPDATE statement. The changes are then rolled back and the block confirms this by printing 
     "changes rolled back".

B2   This block uses SQL%NOTFOUND to check Whether the enrollment for a specific student and course was successfully deleted 
    successfully deleted,testing it with (1050,999) and (1050, 105). SQL%ISOPEN always return FALSE because and implicit SQL cursor
    used by DELETE is automatically closed after the statement finishes and each run is rolled back 

C1  This block uses explicit cursor with %ROWTYPE to fetch and display the 2024-09-01 student cohort in descending GPA order using OPEN,FETCH,
    a basic Loop and Close. The total number of students and average GPA are calculated inside the using the loop using a counter and running GPA total rather than the AVG function

C2  This block demonstrates cursor attributes %ISOPEN and %ROWCOUNT by checking the cursor state before opening after opening after 
    and closing while printing the top five highest-paid employees.%ROWCOUNT after the loop is only 5 because the loop stops after five
    fetches so it does not represent the total number of employees in the table 

D1  This block uses a parameterized cursor and a FOR loop to generate roster for courses 101,103 and 110 displaying each student's name score 
    and grade while handling NULL scores as "not graded." it also calculates the total stuents graded students and revenge graded score for each course aor prints "no students enrolled" when a course has no students.

D2  This block uses an outer cursor FOR Loop to process each department calculate its average salary and pass that average
    to a two-parameter cursor that finds employees earning above it. it displays each qualifying employee and how far their salary is above
    the departments average handles departments with no staff and prints the total number of employees listed 

E1  This block uses one sys_refcursor to generate three different student reports based on the value of V_report,while using one common fetch 
    loop to display their result. it also demonstrates %ROWCOUNT and handles an individual report type by printing "unkown report type" without opening the cursor.

F1  This block uses a FOR UPDATE OF score , grade cursor and WHERE CURRENT OF to safely apply the approved 3-point curve to graded enrollments 
    in course 101 with score below 80. it recalculates each letter grade prints the before and after result, reports the number of enrollments 
    curved and rolls back at the changes at the end.

G1  This block generates a Computer Scierce course perfomance report using an explicit outer cursor and a parameterized inner cursor FOR loop 
    calculating enrollment, grading statistics , averages perfomance labels  and below average students inside the loops . it also produces a final summary showing the number of course processed the course with the highest average and the total number of below average students without using separate aggregate queries.

    