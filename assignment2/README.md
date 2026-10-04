Course Code/Name: INSY8311 - Database Development with PL/SQL
Lecturer Names: Eliee Kayitare
Assignment 2: PL/SQL Fundamentals
Date: 04.October.2026
Names: IRADUKUNDA Pacifique
ID: 29752

Approach Used

Section A: SQL Recap
A1.

(a)i used a LEFT JOIN to connect departments with employees, then used aggregate functions (COUNT/SUM/AVG) to find number of employees, total salaries,average salary,then used nvl to show 0 when no employees or salary , then used  correlated subquery to count courses,then used  GROUP BY each department name and location , and ORDER BY total salary descending.

(b)i used a join to connect the departments and employees, then used sum to calculate the total salary for each department.i used group by to group by department and having to display only departments whose salary is greater than the budget.

Section B: Variables, %TYPE, %ROWTYPE and DBMS_OUTPUT

B1.I declared and initialised four variables: course name, credits, semester start date and boolean variable.i used if else to check whether it has 3 or more credits.i also used another if else statement to display true or false text

B2.i used %type to declare variables with the same data type as the columns in the courses table, then used select into to fetch the course information fo course_id = 110 and stores it in variables and then used if statement to check if max students are 25 or fewer and print the message.

B3.i used %rowtype to create a variable that can hold an entire row, then used select into to fetch data, then used extract(year from hire date) to get the year and used mnths between to calculate the months employee has worked at the company and used tunc() to convert months into years.

Section C: IF / ELSIF / ELSE Conditions

C1.I used %type to declare variables with their data types in employees table, then used select into to fetch data where employee where id is 1 and used if/else if/else to classify employees and then printed them out using dbms_output.put_line.

C2.I used select into to fetch the course data,counted the enrolled students using count, and then used if/elsif/else to check enrolled level compared to the maximum capacity.then i outputed the data using dbms_output.put_line.

C3.I used %TYPE variables to store the student information, then used SELECT INTO to fetch student 1020. I calculated the student's age using MONTHS_BETWEEN and TRUNC. After that, I used IF/ELSIF/ELSE to classify the student according to age. Finally, I extracted the enrollment year and used another IF/ELSE statement to display when the student joined.

Section D: CASE Statements and Expressions

D1.I used SELECT INTO to fetched the score and stored grade , then used a searched CASE statement to calculate the correct grade based on the score. Finally, I compared the calculated grade with the stored grade using an IF statement and printed whether they matched.

D2.I used %TYPE variables and SELECT INTO to fetch the Computer Science department and its budget. I used a simple CASE statement to assign the building code based on the department name. Then I used another CASE expression to classify the budget as Well Funded, Adequately Funded, or Underfunded. Finally, I used DBMS_OUTPUT.PUT_LINE to display the results.

D3.I used %TYPE variables to store the employee information and SELECT INTO to fetch employee 14. I then used a searched CASE statement to assign a rank number and rank title based on the employee's job title. I used LIKE to check job titles containing specific words. Finally, I used an IF statement to check the employee's rank and salary and determine whether they are eligible for promotion.

Section E: Loops

E1.I used a LOOP to process courses starting from course 101. In each iteration, I used SELECT INTO to get the course name and credits, then added the credits and tuition to the running totals. I used EXIT WHEN to stop the loop once the total credits reached 15 or more. Finally, I displayed the total credits, total tuition, and average cost per credit.

E2.I used an explicit cursor and a WHILE loop to process the Computer Science employees one by one. For each employee, I calculated the total number of employees and total salary, counted high and low earners based on their salaries, and checked for the highest-paid employee. After processing all employees, I closed the cursor and displayed the salary report using DBMS_OUTPUT.PUT_LINE.

E3.I used a numeric FOR loop to process student IDs from 1001 to 1010. For each student, I used SELECT INTO to get their name and GPA and used COUNT to find their number of enrollments. I then used two CASE statements to classify the student's academic performance and course load. Finally, I counted the students in each performance category and printed the results using DBMS_OUTPUT.

Section F: Combined Challenge

F1.I used %ROWTYPE to fetch the complete employee record and then calculated the employee's years of service. I used an IF/ELSIF/ELSE statement to determine the service status and a CASE statement to assign the salary pay grade. I also checked whether the employee qualifies for a salary raise and calculated the proposed salary. Finally, I used a cursor FOR loop to examine employees in the same department, count colleagues, find the highest department salary, and count colleagues earning more than the selected employee. The results are then displayed as a formatted employee profile report.

Section G: SQL

G1.I used one plain SQL query with aggregate functions and CASE expressions to calculate the salary information for the Computer Science department. The query counts employees, calculates the total and average salary, counts high and low earners, and identifies the highest-paid employee. This approach calculates the results directly from the database without using a PL/SQL loop.


What I Learned

From this work, I learned how to use different PL/SQL concepts such as variables, %TYPE, %ROWTYPE, SELECT INTO, IF/ELSIF/ELSE statements, CASE statements, loops, cursors, and exception handling. The exercises helped me understand the difference between using PL/SQL for step-by-step processing and using plain SQL for getting summary results directly from the database.

Challenges Faced

The biggest challenge was making my PL/SQL reports produce the same numbers as the equivalent plain SQL queries. It forced me to think about what each block was actually computing rather than just getting it to run.