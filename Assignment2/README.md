Student: Uwimpuhwe Luce Clemence | ID: 20251IMA036

TASK: README.md report

===========================================



TASK A1: USE LEFT JOIN AND SCORRELATED SUBQUERY

**Comment**:i used a left join to join the department table to employees table so we can see department with no employees then a subquerry for the course count.



**question**: explain in two or three sentences why joining EMPLOYEES and COURSES

to DEPARTMENTS in the same query would give wrong counts.

\-> this would result in every employee being matched to each course within the same department hence creating all the possible matches and this would not give the exact number of employees in each department and the department with no employees and no courses would not show.



===========================================

TASK A2: GROUP BY AND HAVING

**Comment**:i used join to join the departments table to employees table, group by to group rows within the departments and having to filter those rows after grouping them to get the one with the total salary bill above average.



===========================================

TASK B1: declaring 4 variables and prinitng them

Comment: i used an if condition for when the credits are greater or more than 3 to print true else false.



===========================================

TASK B2: using select into and variables declared eith %type

Comment: i used the %type so that the variables declared are the same type as the one in the database, if function in order to get where the courses are 25 or below and an exception for when the 110 id is not found.



===========================================

TASK B3: Declare a variable of type employees%ROWTYPE and fetch the full row for employee\_id 22.

Comment: i used %rowtype in order to declare one variable that will hold all selected columns we want to fetch to match their data type, extract to get the year in which the employee was hired in, trunc, months\_between and sysdate to calculate the number of years she complted or worked in the company.





===========================================

TASK C1: employee commission checker

Comment: i used if/elsif/else for the conditions given in the question so that they are met when fetching the employee with id=1



===========================================

TASK C2: course availability check

Comment: i used a join to join the courses table to enrollments table in order to get the number of those currently enrolled, if/elsif/else for the condition given in the question.



===========================================

TASK C3: student age check

Comment: i used trunc, months\_between and sysdate in order to get the age of the student, if/elsif/else to determine if the student is matrue, traditional or a minor and another if to determine which cohort he is in.



===========================================

TASK D1: score to grade conversion

Comment: i used case to convert the score into grades, if to see if the new computed grades matched the stored grades.

lesson learned: i got to revise the notes and check the case syntax and the difference between simple case and search case 



===========================================

TASK D2: department building codes

Comment: i used a simple case in order to give each department abuilding code, a search case in order to classify the bugdet into status.

challenge: i had made mistakes where some line were missing symbols or i misspelled the words.



===========================================

TASK D3: job title rank

Comment: i used search case in order to assign ranks and rank titles to employees based on their job title'

challenge: i had made mistakes where some line were missing symbols



===========================================

TASK E1: basic loop: tuition fee calculator

Comment: used a simple loop to display the required outputs from the question.

challenge: it was challenging because the question required a lot of columns to be selected, variable to declare among other. and it was also challenging because it is much harder than the one we studied in class.



===========================================

TASK E2: while loop: department salary report.

Comment: used a while loop to process every employee in the Computer Science department.add to the total salary, count high earners, low earners and track the highestpaid employee. 

challenge: while loop for this question was confusing since the question was asking a lot, i had to check the notes multiple time and also make research to get it right.



===========================================

TASK E3: FOR Loop: Academic Performance Table.

Comment: used for loop over students id 1001 to 1010, case to assign perfomance titles.

challenge: i have not yet mastered well the for loop syntax especially when i have select multiple columns so i had to check the notes multiple times.



===========================================

TASK F1: Combined Challenge

comment:

* step 1: i select the row using employees%type
* step2: used a case to assign pay grade from 1 to 5
* step3: used a for loop over all employees in tom's department excluding him to find the highest salary and count how many workmates earn  more than tom
* step4: used dbms\_output.put\_line to print the report as instructed in the question.

challenge faced: since it was a lot of query lines to type, i sometimes misspelled the words, forgot some symbols and also had to check the syntax for the for loop since i have not yet memorized it.

lesson learned: i learned to double check my work and revised the for loop syntax.



===========================================

TASK G1: SQL

comment: i used two SQL queries to display the same output as the one i got in question E2.







